#!/usr/bin/env python3
"""Adds the Khronos OpenXR loader and the manifest entries Quest needs to an exported APK.
usage: patch_apk.py unpacked_apk_dir openxr_loader.aar"""
import sys, zipfile, pathlib

apk, aar = pathlib.Path(sys.argv[1]), sys.argv[2]
with zipfile.ZipFile(aar) as z:
    (apk / "lib/arm64-v8a/libopenxr_loader.so").write_bytes(z.read("jni/arm64-v8a/libopenxr_loader.so"))

path = apk / "AndroidManifest.xml"
m = path.read_text()

def add_before(marker, text):
    global m
    assert marker in m, "manifest is missing " + marker
    m = m.replace(marker, text + marker, 1)

add_before("<application", """<uses-feature android:name="android.hardware.vr.headtracking" android:required="true" android:version="1"/>
    <uses-permission android:name="org.khronos.openxr.permission.OPENXR"/>
    <uses-permission android:name="org.khronos.openxr.permission.OPENXR_SYSTEM"/>
    <queries>
        <provider android:authorities="org.khronos.openxr.runtime_broker;org.khronos.openxr.system_runtime_broker"/>
        <intent><action android:name="org.khronos.openxr.OpenXRRuntimeService"/></intent>
        <intent><action android:name="org.khronos.openxr.OpenXRApiLayerService"/></intent>
    </queries>
    """)
add_before('<category android:name="android.intent.category.LAUNCHER"', """<category android:name="com.oculus.intent.category.VR"/>
                <category android:name="org.khronos.openxr.intent.category.IMMERSIVE_HMD"/>
                """)
add_before("</application>", """<meta-data android:name="com.oculus.supportedDevices" android:value="quest2|questpro|quest3|quest3s"/>
    """)
path.write_text(m)
