TARGET := iphone:clang:10.3:6.0
ARCHS = armv7 armv7s arm64

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = RetroBoxFamilyPrefs
RetroBoxFamilyPrefs_FILES = RBFPrefsRootListController.m RBFAppPickerViewController.m ../RBFConfigManager.m
RetroBoxFamilyPrefs_INSTALL_PATH = /Library/PreferenceBundles
RetroBoxFamilyPrefs_FRAMEWORKS = UIKit Foundation
RetroBoxFamilyPrefs_PRIVATE_FRAMEWORKS = Preferences
RetroBoxFamilyPrefs_LIBRARIES = c++abi
RetroBoxFamilyPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
ifeq ($(THEOS_CURRENT_ARCH),armv7)
RetroBoxFamilyPrefs_CFLAGS += -mno-thumb
endif
ifeq ($(THEOS_CURRENT_ARCH),armv7s)
RetroBoxFamilyPrefs_CFLAGS += -mno-thumb
endif

include $(THEOS_MAKE_PATH)/bundle.mk
internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/RetroBoxFamilyPrefs.plist$(ECHO_END)
