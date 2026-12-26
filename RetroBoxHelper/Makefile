TARGET := iphone:clang:9.3:6.0
ARCHS = armv7 arm64
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = RetroBoxHelper
RetroBoxHelper_FILES = Tweak.xm
RetroBoxHelper_LIBRARIES = c++
RetroBoxHelper_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
