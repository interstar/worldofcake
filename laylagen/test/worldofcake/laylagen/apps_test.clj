(ns worldofcake.laylagen.apps-test
  (:require [clojure.java.io :as io]
            [clojure.string :as str]
            [clojure.test :refer [deftest is testing]]
            [worldofcake.laylagen.apps :as apps]))

(defn- temp-apps-dir []
  (let [dir (.toFile (java.nio.file.Files/createTempDirectory "woc-apps" (make-array java.nio.file.attribute.FileAttribute 0)))]
    (.deleteOnExit dir)
    dir))

(defn- put! [root rel content]
  (let [f (io/file root rel)]
    (.mkdirs (.getParentFile f))
    (spit f content)))

(defn- good-app! [root id]
  (put! root (str id "/manifest.edn")
        (pr-str {:id id :name (str/upper-case id) :status :stable
                 :targets {:openfl {} :web {:class (str id ".web.W")}}}))
  (put! root (str id "/openfl.edn") "{}")
  (put! root (str id "/openfl/project.xml") "<project/>")
  (put! root (str id "/web.edn") "{}")
  (put! root (str id "/web/haxe/" id "/web/W.hx") "class W {}"))

(defn- errors-of [root]
  (try (apps/read-manifests root) []
       (catch clojure.lang.ExceptionInfo e (:errors (ex-data e)))))

(deftest reads-manifests-sorted-and-skips-folders-without-one
  (let [root (temp-apps-dir)]
    (good-app! root "zed")
    (good-app! root "alpha")
    (.mkdirs (io/file root "scratch"))
    (let [{:keys [apps skipped]} (apps/read-manifests root)]
      (is (= ["alpha" "zed"] (map :id apps)))
      (is (= ["scratch"] skipped)))))

(deftest reports-every-problem
  (let [root (temp-apps-dir)]
    (good-app! root "ok")
    (put! root "bad/manifest.edn"
          (pr-str {:id "other" :name "" :status :maybe :requires #{:nothing}
                   :targets {:juce {} :rack {} :mars {}}}))
    (let [errors (errors-of root)]
      (testing "all of bad's problems, none of ok's"
        (is (every? #(str/starts-with? % "bad/") errors))
        (doseq [needle [":id is \"other\"" ":name" ":status" ":requires" "unknown target :mars"
                        ":juce needs juce/plugin.cmake" ":juce needs :plugin" ":rack needs rack/plugin.json"]]
          (is (some #(str/includes? % needle) errors) needle))))))

(deftest checks-the-web-entry-class
  (let [root (temp-apps-dir)]
    (good-app! root "w")
    (put! root "w/manifest.edn" (pr-str {:id "w" :name "W" :status :stable :targets {:web {:class "w.web.Missing"}}}))
    (is (some #(str/includes? % "w.web.Missing has no web/haxe/w/web/Missing.hx") (errors-of root)))))

(deftest rejects-ids-that-cannot-name-variables
  (let [root (temp-apps-dir)]
    (put! root "my-app/manifest.edn" (pr-str {:id "my-app" :name "M" :status :stable :targets {:openfl {}}}))
    (is (some #(str/includes? % "lower case letters, digits and underscores") (errors-of root)))))

(deftest warns-about-unlisted-target-folders
  (let [root (temp-apps-dir)]
    (good-app! root "a")
    (.mkdirs (io/file root "a/rack"))
    (is (= ["a: has rack/ but :targets doesn't list :rack"] (:warnings (apps/read-manifests root))))))

(deftest writes-lists-for-every-build-tool
  (let [root (temp-apps-dir)]
    (good-app! root "a")
    (let [files (apps/files (:apps (apps/read-manifests root)))]
      (is (str/includes? (files "apps.sh") "WOC_ALL_APPS=(a)"))
      (is (str/includes? (files "apps.sh") "WOC_APP_TARGETS_a='openfl web'"))
      (is (str/includes? (files "apps.sh") "WOC_APP_WEB_CLASS_a=a.web.W"))
      (is (str/includes? (files "apps.json") "\"targets\":{\"openfl\":{},\"web\":{\"class\":\"a.web.W\"}}"))
      (is (str/includes? (files "apps.cmake") "set(WOC_JUCE_APPS )")))))
