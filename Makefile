THEOS_PACKAGE_SCHEME = rootless
ARCHS = arm64
TARGET := iphone:clang:latest:15.0
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = GravityIcons

GravityIcons_FILES = Tweak.x
GravityIcons_CFLAGS = -fobjc-arc
GravityIcons_FRAMEWORKS = UIKit CoreMotion QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
