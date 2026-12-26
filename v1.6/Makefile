ARCHS = arm64e
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = roothide
INSTALL_TARGET_PROCESSES = SpringBoard
include $(THEOS)/makefiles/common.mk

TWEAK_NAME = BetterAlarmLifetimeFix
BetterAlarmLifetimeFix_FILES = Tweak.m SwipeGuard.m
BetterAlarmLifetimeFix_CFLAGS = -fobjc-arc -Wall -Wextra
BetterAlarmLifetimeFix_FRAMEWORKS = Foundation UIKit

include $(THEOS_MAKE_PATH)/tweak.mk
