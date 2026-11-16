(ns worldofcake.laylagen.apps
  "App manifests (apps/<app>/manifest.edn): which apps exist and which targets each is built for.

  Reads every manifest, checks it against the app's files, and writes the lists the build scripts
  use, so no script or core file names an app:
    generated/apps/apps.json   for PowerShell, Python, CMake and Node
    generated/apps/apps.sh     for bash (plain variables; works with bash 3)
    generated/apps/apps.cmake  the JUCE plugins

  Which of the listed apps a build includes (stable only, or incubating too; only those whose
  requirements are present) is the scripts' decision: core/scripts/apps.sh and Apps.ps1."
  (:require [clojure.edn :as edn]
            [clojure.java.io :as io]
            [clojure.string :as str]
            [worldofcake.laylagen.main :as main]))

(def target-files
  "Files each target needs, relative to apps/<app>/."
  {:openfl ["openfl.edn" "openfl/project.xml"]
   :juce ["juce.edn" "juce/plugin.cmake"]
   :rack ["rack.edn" "rack/plugin.json" "rack/Makefile"]
   :web ["web.edn"]})

(def statuses #{:stable :incubating})
(def requirements #{:goldenpond})

(defn- problems
  "What is wrong with one manifest, as messages."
  [app-dir dir-name manifest]
  (let [{:keys [id name status targets requires]} manifest
        file (fn [rel] (io/file app-dir rel))]
    (concat
     (when-not (map? manifest) ["is not a map"])
     (when (not= id dir-name) [(str ":id is " (pr-str id) ", but the folder is " dir-name)])
     ;; Ids name script variables and CMake variables, so: lower case letters, digits, underscores.
     (when-not (and (string? id) (re-matches #"[a-z][a-z0-9_]*" id))
       [":id must be lower case letters, digits and underscores, starting with a letter"])
     (when-not (and (string? name) (seq name)) [":name must be a non-empty string"])
     (when-not (statuses status) [(str ":status must be one of " (str/join " " (sort statuses)))])
     (when-not (and (set? (or requires #{})) (every? requirements (or requires #{})))
       [(str ":requires must be a set of " (str/join " " (sort requirements)))])
     (if-not (and (map? targets) (seq targets))
       [":targets must be a non-empty map of target to options"]
       (for [[target options] (sort-by key targets)
             problem (concat
                      (when-not (target-files target)
                        [(str "unknown target " target " (known: " (str/join " " (sort (keys target-files))) ")")])
                      (when-not (map? options) [(str target " options must be a map")])
                      (for [rel (target-files target) :when (not (.isFile (file rel)))]
                        (str target " needs " rel))
                      (when (= target :juce)
                        (when-not (and (string? (:plugin options)) (re-matches #"[A-Za-z][A-Za-z0-9]*" (:plugin options)))
                          [":juce needs :plugin, the CMake target suffix (WorldOfCake<plugin>)"]))
                      (when (= target :web)
                        (let [class (:class options)]
                          (cond
                            (not (string? class)) [":web needs :class, the bundle's entry class"]
                            (not (.isFile (file (str "web/haxe/" (str/replace class "." "/") ".hx"))))
                            [(str ":web :class " class " has no web/haxe/" (str/replace class "." "/") ".hx")]))))]
         problem)))))

(defn- warnings
  "Target folders an app has but doesn't list (built by nothing)."
  [app-dir manifest]
  (for [target [:openfl :juce :rack :web]
        :when (and (.isDirectory (io/file app-dir (name target)))
                   (not (contains? (:targets manifest) target)))]
    (str (:id manifest) ": has " (name target) "/ but :targets doesn't list " target)))

(defn read-manifests
  "Every app under apps-dir with a manifest, sorted by id. Throws listing every problem found."
  [apps-dir]
  (let [dirs (->> (.listFiles (io/file apps-dir))
                  (filter #(.isDirectory %))
                  (remove #(str/starts-with? (.getName %) "."))
                  (sort-by #(.getName %)))
        read-one (fn [dir]
                   (let [f (io/file dir "manifest.edn")]
                     (if-not (.isFile f)
                       {:skipped (.getName dir)}
                       (let [m (try (edn/read-string (slurp f))
                                    (catch Exception e {::unreadable (.getMessage e)}))]
                         (if-let [why (::unreadable m)]
                           {:errors [(str (.getName dir) "/manifest.edn: can't be read: " why)]}
                           {:manifest m
                            :errors (for [p (problems dir (.getName dir) m)]
                                      (str (.getName dir) "/manifest.edn: " p))
                            :warnings (warnings dir m)})))))
        results (map read-one dirs)
        errors (mapcat :errors results)]
    (when (seq errors)
      (throw (ex-info (str "App manifest problems:\n  " (str/join "\n  " errors)) {:errors (vec errors)})))
    {:apps (vec (keep :manifest results))
     :skipped (vec (keep :skipped results))
     :warnings (vec (mapcat :warnings results))}))

;; ------------------------------------------------------------------ outputs

(defn- json [x]
  (cond
    (map? x) (str "{" (str/join "," (for [[k v] x] (str (json (if (keyword? k) (name k) (str k))) ":" (json v)))) "}")
    (or (vector? x) (seq? x) (set? x)) (str "[" (str/join "," (map json (if (set? x) (sort-by str x) x))) "]")
    (keyword? x) (json (name x))
    (string? x) (str "\"" (-> x (str/replace "\\" "\\\\") (str/replace "\"" "\\\"") (str/replace "\n" "\\n")) "\"")
    (nil? x) "null"
    :else (str x)))

(defn- app-json [{:keys [id name description status requires targets]}]
  (array-map :id id :name name :description (or description "") :status status
             :requires (vec (sort (map clojure.core/name (or requires #{}))))
             :targets (into (sorted-map) (for [[t o] targets] [(clojure.core/name t) o]))))

(defn- render-json [apps]
  (str (json {:generated-by "worldofcake.laylagen.apps from apps/*/manifest.edn"
              :apps (mapv app-json apps)})
       "\n"))

(defn- sh-quote [s] (str "'" (str/replace (str s) "'" "'\\''") "'"))

(defn- render-sh [apps]
  (str "# Generated from apps/*/manifest.edn by worldofcake.laylagen.apps. Do not edit.\n"
       "# Read it through core/scripts/apps.sh, which picks the apps a build includes.\n"
       "WOC_ALL_APPS=(" (str/join " " (map :id apps)) ")\n"
       (apply str
              (for [{:keys [id name status requires targets]} apps]
                (str "WOC_APP_NAME_" id "=" (sh-quote name) "\n"
                     "WOC_APP_STATUS_" id "=" (clojure.core/name status) "\n"
                     "WOC_APP_TARGETS_" id "=" (sh-quote (str/join " " (map clojure.core/name (sort (keys targets))))) "\n"
                     "WOC_APP_REQUIRES_" id "=" (sh-quote (str/join " " (sort (map clojure.core/name (or requires #{}))))) "\n"
                     (when-let [p (get-in targets [:juce :plugin])] (str "WOC_APP_JUCE_PLUGIN_" id "=" p "\n"))
                     (when-let [c (get-in targets [:web :class])] (str "WOC_APP_WEB_CLASS_" id "=" c "\n")))))))

(defn- render-cmake [apps]
  (let [juce (filter #(get-in % [:targets :juce]) apps)]
    (str "# Generated from apps/*/manifest.edn by worldofcake.laylagen.apps. Do not edit.\n"
         "# Every app with a JUCE target; core/juce/CMakeLists.txt adds each one's juce/plugin.cmake.\n"
         "set(WOC_JUCE_APPS " (str/join " " (map :id juce)) ")\n"
         (apply str
                (for [{:keys [id status targets]} juce]
                  (str "set(WOC_JUCE_PLUGIN_" id " " (get-in targets [:juce :plugin]) ")\n"
                       "set(WOC_JUCE_STATUS_" id " " (name status) ")\n"))))))

(defn files [apps]
  {"apps.json" (render-json apps)
   "apps.sh" (render-sh apps)
   "apps.cmake" (render-cmake apps)})

(defn -main [& args]
  (try
    (let [options (#'main/parse-args args)
          root (get options "--root" ".")
          output (get options "--output" (str root "/generated/apps"))
          {:keys [apps skipped warnings]} (read-manifests (io/file root "apps"))]
      (doseq [w warnings] (binding [*out* *err*] (println "warning:" w)))
      (doseq [s skipped] (binding [*out* *err*] (println (str "warning: apps/" s " has no manifest.edn; not built"))))
      (main/write-or-check! (files apps) output (boolean (get options "--check")))
      (println (str "Apps: " (str/join " " (map :id apps)))))
    (catch clojure.lang.ExceptionInfo e
      (binding [*out* *err*] (println (.getMessage e)))
      (System/exit 1))))
