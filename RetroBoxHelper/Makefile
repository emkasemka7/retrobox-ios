TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 arm64
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = RetroBoxHelper
RetroBoxHelper_FILES = Tweak.x
RetroBoxHelper_CFLAGS = -fobjc-arc
ifeq ($(THEOS_CURRENT_ARCH),armv7)
RetroBoxHelper_CFLAGS += -mno-thumb
endif

include $(THEOS_MAKE_PATH)/tweak.mk
