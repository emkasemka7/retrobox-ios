TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 arm64
_THEOS_PLATFORM_DPKG_DEB_COMPRESSION = gzip

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = RetroBoxApp
RetroBoxApp_FILES = main.m RBAppDelegate.m RBThemeManager.m RBStoreData.m RBArchiveClient.m RBInstaller.m RBDownloadManager.m RBAppCell.m RBFeaturedViewController.m RBSearchViewController.m RBTweaksViewController.m RBAppDetailViewController.m RBDownloadsViewController.m RBSettingsViewController.m
RetroBoxApp_FRAMEWORKS = UIKit Foundation QuartzCore CoreGraphics MobileCoreServices
RetroBoxApp_LIBRARIES = c++abi
RetroBoxApp_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
ifeq ($(THEOS_CURRENT_ARCH),armv7)
RetroBoxApp_CFLAGS += -mno-thumb
endif
RetroBoxApp_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk
