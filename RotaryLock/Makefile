TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 arm64
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = RotaryLock
RotaryLock_FILES = Tweak.xm RotaryDialView.m
RotaryLock_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -fno-exceptions
RotaryLock_CXXFLAGS = -fobjc-arc -Wno-deprecated-declarations -fno-exceptions
ifeq ($(THEOS_CURRENT_ARCH),armv7)
RotaryLock_CFLAGS += -mno-thumb
endif
RotaryLock_FRAMEWORKS = UIKit Foundation CoreGraphics AudioToolbox QuartzCore
RotaryLock_LIBRARIES = c++abi

include $(THEOS_MAKE_PATH)/tweak.mk
