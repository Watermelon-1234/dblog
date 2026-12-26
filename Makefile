TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e
INSTALL_TARGET_PROCESSES := dblog
ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
THEOS_PACKAGE_ARCH := iphoneos-arm64
else
THEOS_PACKAGE_ARCH := iphoneos-arm
endif
export THEOS_PACKAGE_ARCH

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME := dblog
dblog_FILES := $(wildcard Sources/dblog/*.swift)
dblog_FRAMEWORKS := UIKit SwiftUI Foundation
dblog_CFLAGS := -fobjc-arc
dblog_CODESIGN_FLAGS := -Sentitlements.plist
dblog_INSTALL_PATH := /Applications

include $(THEOS_MAKE_PATH)/application.mk

# Rootless (Dopamine / palera1n rootless):  make package THEOS_PACKAGE_SCHEME=rootless
# Rootful:                                  make package
