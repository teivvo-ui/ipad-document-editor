TARGET := iphone:clang:10.3:9.0
ARCHS := armv7
THEOS_PACKAGE_SCHEME := rootful
INSTALL_TARGET_PROCESSES := MiniWriter

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = MiniWriter
MiniWriter_FILES = main.m AppDelegate.m DocumentStore.m LibraryController.m EditorController.m ExportController.m DOCXExporter.m ZIPWriter.m PDFExporter.m
MiniWriter_FRAMEWORKS = UIKit Foundation CoreGraphics
MiniWriter_CFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter
MiniWriter_LDFLAGS = -lz
MiniWriter_RESOURCE_DIRS = Resources

include $(THEOS_MAKE_PATH)/application.mk
