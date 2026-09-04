#!/usr/bin/env bb

;; Babashka port of zoom-blink: same poll loop and colour mapping as the Swift
;; binary, but the blink(1) is driven through babashka.ffi against Homebrew's
;; libBlink1.dylib (brew install blink1), and Zoom is inspected with the
;; original AppleScript rather than the Accessibility API.
;;
;; Run:  mise exec -- bb bb/zoom-blink.clj        poll loop
;;       mise exec -- bb bb/zoom-blink.clj off    turn the light off
;; Needs bb >= 1.13.220 (first release with babashka.ffi).
;;
;; Only one process can hold the blink(1) open, so stop the launchd service
;; (mise run stop) before running this.
;;
;; Unlike the Swift version there is no in-process cleanup on exit: bb (a
;; GraalVM native image) neither runs JVM shutdown hooks nor honours
;; sun.misc.Signal / an ffi/callback signal(2) handler for SIGTERM or SIGINT —
;; all three were tried and the handler never fires. So the light has to be
;; cleared from outside, e.g.
;;
;;   sh -c 'bb bb/zoom-blink.clj & c=$!;
;;          trap "kill $c; wait $c; bb bb/zoom-blink.clj off" EXIT; wait $c'

(require '[babashka.ffi :as ffi]
         '[babashka.process :as p]
         '[clojure.string :as str])

;; --- blink1 FFI -------------------------------------------------------------

(def lib
  (ffi/load-library ["/opt/homebrew/opt/blink1/lib/libBlink1.dylib"
                     "/usr/local/opt/blink1/lib/libBlink1.dylib"]))

(def enumerate (ffi/cfn lib "blink1_enumerate" [] :int))
(def open-dev (ffi/cfn lib "blink1_open" [] :pointer))
(def close-dev (ffi/cfn lib "blink1_close_internal" [:pointer] :void))
(def fade-to-rgb
  (ffi/cfn lib "blink1_fadeToRGB" [:pointer :uint16 :uint8 :uint8 :uint8] :int))

(def fade-millis 300)

(def device (atom nil))

(defn- opened []
  (or @device
      (when (pos? (enumerate))
        (let [d (open-dev)]
          (when-not (ffi/null? d)
            (reset! device d))))))

(defn- close! []
  (when-let [d @device]
    (close-dev d)
    (reset! device nil)))

(defn set-color! [[r g b]]
  (if-let [d (opened)]
    (when (neg? (fade-to-rgb d fade-millis r g b))
      (close!)
      :write-failed)
    :no-device))

;; --- Zoom status ------------------------------------------------------------

(def zoom-script
  "tell application \"System Events\"
     if not (exists process \"zoom.us\") then return \"false,false,false,false\"
     tell process \"zoom.us\"
       if not (exists menu bar 1) then return \"true,false,false,false\"
       if not (exists menu bar item \"Meeting\" of menu bar 1) then return \"true,false,false,false\"
       set items_ to name of menu items of menu 1 of menu bar item \"Meeting\" of menu bar 1
       set muted to items_ contains \"Unmute Audio\"
       set video to items_ contains \"Stop Video\"
       return \"true,true,\" & muted & \",\" & video
     end tell
   end tell")

(defn zoom-status []
  (let [{:keys [exit out err]} (p/shell {:out :string :err :string :continue true}
                                        "osascript" "-e" zoom-script)]
    (if (zero? exit)
      (zipmap [:running :in-meeting :mic-muted :video-on]
              (map #(= "true" %) (str/split (str/trim out) #",")))
      {:error (str/trim err)})))

;; --- Colour mapping + loop --------------------------------------------------

(def colors {:off [0 0 0] :idle [20 20 20] :live [128 255 128]
             :muted [0 255 0] :no-video [255 255 0] :error [255 0 0]})

(defn color-for [{:keys [running in-meeting mic-muted video-on]}]
  (colors (cond (not running) :off
                (not in-meeting) :idle
                (and video-on (not mic-muted)) :live
                video-on :muted
                :else :no-video)))

(def ^:private last-log (atom nil))

(defn- log [msg]
  (when-not (= msg @last-log)
    (reset! last-log msg)
    (println (str (java.time.Instant/now)) msg)))

(defn- tick []
  (let [{:keys [error] :as status} (zoom-status)
        color (if error (:error colors) (color-for status))
        problem (set-color! color)]
    (log (str (or error (pr-str status)) (when problem (str " [" (name problem) "]"))))
    (if (or error problem) 5000 2000)))

(defn -main [& [cmd]]
  (if (= "off" cmd)
    (do (log (str "off " (set-color! (:off colors)))) (close!))
    (do (log "Starting zoom-blink")
        (loop [] (Thread/sleep (tick)) (recur)))))

(when (= *file* (System/getProperty "babashka.file")) (apply -main *command-line-args*))
