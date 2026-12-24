# Builds the iPhone app on Linux with Theos. Use ./build-ipa.sh, which also checks the result.
# Needs Theos with its Swift toolchain and iPhoneOS16.5.sdk: see docs/install.md.
# iOS brings Swift's runtime along since 12.2, so the app does not have to.
TARGET := iphone:clang:16.5:12.2
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

CORE := Packages/FilmCamCore/Sources

# The two package modules, linked into the app.
LIBRARY_NAME := FilmCamCore FilmCamFilters
FilmCamCore_FILES := $(wildcard $(CORE)/FilmCamCore/*.swift)
FilmCamCore_LINKAGE_TYPE := static
FilmCamFilters_FILES := $(wildcard $(CORE)/FilmCamFilters/*.swift)
FilmCamFilters_LINKAGE_TYPE := static
FilmCamFilters_SWIFTFLAGS = -I$(THEOS_OBJ_DIR)

APPLICATION_NAME := FilmCam
FilmCam_FILES := $(wildcard FilmCam/*/*.swift)
FilmCam_RESOURCE_DIRS := Resources
FilmCam_SWIFTFLAGS = -I$(THEOS_OBJ_DIR)
# Newer iOS moved AVAudioSession and Swift's Foundation into other libraries. Theos's linker does not know where iOS 12
# has them, and the app would not start. LLVM's does, with a stub for Foundation.
STUB := $(THEOS_BUILD_DIR)/build/libswiftFoundation.tbd
FilmCam_LDFLAGS = -fuse-ld=$(THEOS)/toolchain/linux/iphone/bin/ld64.lld -mlinker-version=711 \
	$(THEOS_OBJ_DIR)/FilmCamFilters.a $(THEOS_OBJ_DIR)/FilmCamCore.a
# The one place before Theos's own "-framework Foundation": the first library that has a symbol wins.
_THEOS_INTERNAL_LDFLAGS += $(if $(filter FilmCam,$(THEOS_CURRENT_INSTANCE)),$(STUB))

include $(THEOS_MAKE_PATH)/library.mk
include $(THEOS_MAKE_PATH)/application.mk

before-all:: $(STUB)
$(STUB): tools/swift-foundation-stub.sh
	@mkdir -p $(@D)
	@tools/swift-foundation-stub.sh $(THEOS)/sdks/iPhoneOS16.5.sdk > $@
