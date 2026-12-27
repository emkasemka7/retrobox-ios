TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 armv7s arm64
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = RetroBoxFamily
RetroBoxFamily_FILES = Tweak.x RBFConfigManager.m RBFTimeManager.m RBFLockOverlayWindow.m
RetroBoxFamily_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics
RetroBoxFamily_LIBRARIES = c++abi
RetroBoxFamily_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
ifeq ($(THEOS_CURRENT_ARCH),armv7)
RetroBoxFamily_CFLAGS += -mno-thumb
endif
ifeq ($(THEOS_CURRENT_ARCH),armv7s)
RetroBoxFamily_CFLAGS += -mno-thumb
endif

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += RetroBoxFamilyPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk
