#!/usr/bin/env python3
"""Generate a minimal Xcode project for PreDosInspectieGlasses."""

from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "PreDosInspectieGlasses"
PROJECT = ROOT / "PreDosInspectieGlasses.xcodeproj"
TARGET_NAME = "PreDosInspectieGlasses"
APP_NAME = "PreDos Inspectie Bril"


def xid(name: str) -> str:
    return hashlib.md5(name.encode("utf-8")).hexdigest()[:24].upper()


def collect_swift() -> list[Path]:
    return sorted(SRC.rglob("*.swift"))


def scheme_xml(*, target_id: str, run_config: str, archive_config: str) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target_id}"
               BuildableName = "{TARGET_NAME}.app"
               BlueprintName = "{TARGET_NAME}"
               ReferencedContainer = "container:{TARGET_NAME}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "{run_config}"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{TARGET_NAME}.app"
            BlueprintName = "{TARGET_NAME}"
            ReferencedContainer = "container:{TARGET_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "{archive_config}"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target_id}"
            BuildableName = "{TARGET_NAME}.app"
            BlueprintName = "{TARGET_NAME}"
            ReferencedContainer = "container:{TARGET_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "{archive_config}"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def target_build_settings(*, entitlements: str, info_plist: str) -> str:
    return f"""				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_ENTITLEMENTS = {entitlements};
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = {info_plist};
				INFOPLIST_PREPROCESS = NO;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = be.predos.inspectie.glasses;
				PRODUCT_NAME = "{APP_NAME}";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;"""


def main() -> None:
    swift_files = collect_swift()
    PROJECT.mkdir(exist_ok=True)

    ids = {
        "project": xid("project"),
        "target": xid("target"),
        "sources": xid("sources"),
        "resources": xid("resources"),
        "frameworks": xid("frameworks"),
        "product": xid("product"),
        "main_group": xid("main_group"),
        "products_group": xid("products_group"),
        "src_group": xid("src_group"),
        "config_group": xid("config_group"),
        "project_configs": xid("project_configs"),
        "target_configs": xid("target_configs"),
        "debug_project": xid("debug_project"),
        "release_project": xid("release_project"),
        "sideload_project": xid("sideload_project"),
        "debug_target": xid("debug_target"),
        "release_target": xid("release_target"),
        "sideload_target": xid("sideload_target"),
        "debug_xcconfig": xid("debug_xcconfig"),
        "release_xcconfig": xid("release_xcconfig"),
        "sideload_xcconfig": xid("sideload_xcconfig"),
        "shared_xcconfig": xid("shared_xcconfig"),
        "secrets_example": xid("secrets_example"),
        "info": xid("info"),
        "info_sideload": xid("info_sideload"),
        "entitlements": xid("entitlements"),
        "entitlements_sideload": xid("entitlements_sideload"),
        "assets": xid("assets"),
        "package": xid("package"),
        "pkg_core": xid("pkg_core"),
        "pkg_camera": xid("pkg_camera"),
        "pkg_mock": xid("pkg_mock"),
        "build_core": xid("build_core"),
        "build_camera": xid("build_camera"),
        "build_mock": xid("build_mock"),
        "assets_build": xid("assets_build"),
    }

    file_refs = []
    build_files = []
    source_builds = []
    for path in swift_files:
        rel = path.relative_to(SRC).as_posix()
        file_id = xid(f"file:{rel}")
        build_id = xid(f"build:{rel}")
        file_refs.append(
            f'\t\t{file_id} /* {path.name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {rel}; sourceTree = "<group>"; }};'
        )
        build_files.append(
            f"\t\t{build_id} /* {path.name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {path.name} */; }};"
        )
        source_builds.append(f"\t\t\t\t{build_id} /* {path.name} in Sources */,")

    children = "\n".join(
        f"\t\t\t\t{xid(f'file:{path.relative_to(SRC).as_posix()}')} /* {path.name} */,"
        for path in swift_files
    )

    wifi_entitlements = "PreDosInspectieGlasses/PreDosInspectieGlasses.entitlements"
    wifi_info = "PreDosInspectieGlasses/Info.plist"
    sideload_entitlements = "PreDosInspectieGlasses/PreDosInspectieGlasses-Sideload.entitlements"
    sideload_info = "PreDosInspectieGlasses/Info-Sideload.plist"

    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_files)}
		{ids["assets_build"]} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {ids["assets"]} /* Assets.xcassets */; }};
		{ids["build_core"]} /* MWDATCore in Frameworks */ = {{isa = PBXBuildFile; productRef = {ids["pkg_core"]} /* MWDATCore */; }};
		{ids["build_camera"]} /* MWDATCamera in Frameworks */ = {{isa = PBXBuildFile; productRef = {ids["pkg_camera"]} /* MWDATCamera */; }};
		{ids["build_mock"]} /* MWDATMockDevice in Frameworks */ = {{isa = PBXBuildFile; productRef = {ids["pkg_mock"]} /* MWDATMockDevice */; }};
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(file_refs)}
		{ids["product"]} /* {TARGET_NAME}.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = {TARGET_NAME}.app; sourceTree = BUILT_PRODUCTS_DIR; }};
		{ids["info"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};
		{ids["info_sideload"]} /* Info-Sideload.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info-Sideload.plist; sourceTree = "<group>"; }};
		{ids["entitlements"]} /* PreDosInspectieGlasses.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = PreDosInspectieGlasses.entitlements; sourceTree = "<group>"; }};
		{ids["entitlements_sideload"]} /* PreDosInspectieGlasses-Sideload.entitlements */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.entitlements; path = PreDosInspectieGlasses-Sideload.entitlements; sourceTree = "<group>"; }};
		{ids["assets"]} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};
		{ids["debug_xcconfig"]} /* Debug.xcconfig */ = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; name = Debug.xcconfig; path = Config/Debug.xcconfig; sourceTree = "<group>"; }};
		{ids["release_xcconfig"]} /* Release.xcconfig */ = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; name = Release.xcconfig; path = Config/Release.xcconfig; sourceTree = "<group>"; }};
		{ids["sideload_xcconfig"]} /* Sideload.xcconfig */ = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; name = Sideload.xcconfig; path = Config/Sideload.xcconfig; sourceTree = "<group>"; }};
		{ids["shared_xcconfig"]} /* Shared.xcconfig */ = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; name = Shared.xcconfig; path = Config/Shared.xcconfig; sourceTree = "<group>"; }};
		{ids["secrets_example"]} /* Secrets.xcconfig.example */ = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; name = Secrets.xcconfig.example; path = Config/Secrets.xcconfig.example; sourceTree = "<group>"; }};
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{ids["frameworks"]} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{ids["build_core"]} /* MWDATCore in Frameworks */,
				{ids["build_camera"]} /* MWDATCamera in Frameworks */,
				{ids["build_mock"]} /* MWDATMockDevice in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{ids["main_group"]} = {{
			isa = PBXGroup;
			children = (
				{ids["src_group"]} /* PreDosInspectieGlasses */,
				{ids["config_group"]} /* Config */,
				{ids["products_group"]} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{ids["products_group"]} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{ids["product"]} /* {TARGET_NAME}.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
		{ids["config_group"]} /* Config */ = {{
			isa = PBXGroup;
			children = (
				{ids["shared_xcconfig"]} /* Shared.xcconfig */,
				{ids["debug_xcconfig"]} /* Debug.xcconfig */,
				{ids["release_xcconfig"]} /* Release.xcconfig */,
				{ids["sideload_xcconfig"]} /* Sideload.xcconfig */,
				{ids["secrets_example"]} /* Secrets.xcconfig.example */,
			);
			name = Config;
			sourceTree = "<group>";
		}};
		{ids["src_group"]} /* PreDosInspectieGlasses */ = {{
			isa = PBXGroup;
			children = (
{children}
				{ids["info"]} /* Info.plist */,
				{ids["info_sideload"]} /* Info-Sideload.plist */,
				{ids["entitlements"]} /* PreDosInspectieGlasses.entitlements */,
				{ids["entitlements_sideload"]} /* PreDosInspectieGlasses-Sideload.entitlements */,
				{ids["assets"]} /* Assets.xcassets */,
			);
			path = PreDosInspectieGlasses;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{ids["target"]} /* {TARGET_NAME} */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {ids["target_configs"]} /* Build configuration list for PBXNativeTarget "{TARGET_NAME}" */;
			buildPhases = (
				{ids["sources"]} /* Sources */,
				{ids["frameworks"]} /* Frameworks */,
				{ids["resources"]} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = {TARGET_NAME};
			packageProductDependencies = (
				{ids["pkg_core"]} /* MWDATCore */,
				{ids["pkg_camera"]} /* MWDATCamera */,
				{ids["pkg_mock"]} /* MWDATMockDevice */,
			);
			productName = {TARGET_NAME};
			productReference = {ids["product"]} /* {TARGET_NAME}.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{ids["project"]} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {{
					{ids["target"]} = {{
						CreatedOnToolsVersion = 16.0;
					}};
				}};
			}};
			buildConfigurationList = {ids["project_configs"]} /* Build configuration list for PBXProject "{TARGET_NAME}" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = "nl-BE";
			hasScannedForEncodings = 0;
			knownRegions = (
				"nl-BE",
				Base,
			);
			mainGroup = {ids["main_group"]};
			packageReferences = (
				{ids["package"]} /* XCRemoteSwiftPackageReference "meta-wearables-dat-ios" */,
			);
			productRefGroup = {ids["products_group"]} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{ids["target"]} /* {TARGET_NAME} */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{ids["resources"]} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{ids["assets_build"]} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{ids["sources"]} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(source_builds)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{ids["debug_project"]} /* Debug */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["debug_xcconfig"]} /* Debug.xcconfig */;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_DYNAMIC_NO_PIC = NO;
				IPHONEOS_DEPLOYMENT_TARGET = 17.2;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 5.0;
			}};
			name = Debug;
		}};
		{ids["release_project"]} /* Release */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["release_xcconfig"]} /* Release.xcconfig */;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				IPHONEOS_DEPLOYMENT_TARGET = 17.2;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_VERSION = 5.0;
				VALIDATE_PRODUCT = YES;
			}};
			name = Release;
		}};
		{ids["sideload_project"]} /* Sideload */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["sideload_xcconfig"]} /* Sideload.xcconfig */;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				IPHONEOS_DEPLOYMENT_TARGET = 17.2;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_VERSION = 5.0;
				VALIDATE_PRODUCT = YES;
			}};
			name = Sideload;
		}};
		{ids["debug_target"]} /* Debug */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["debug_xcconfig"]} /* Debug.xcconfig */;
			buildSettings = {{
{target_build_settings(entitlements=wifi_entitlements, info_plist=wifi_info)}
			}};
			name = Debug;
		}};
		{ids["release_target"]} /* Release */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["release_xcconfig"]} /* Release.xcconfig */;
			buildSettings = {{
{target_build_settings(entitlements=wifi_entitlements, info_plist=wifi_info)}
			}};
			name = Release;
		}};
		{ids["sideload_target"]} /* Sideload */ = {{
			isa = XCBuildConfiguration;
			baseConfigurationReference = {ids["sideload_xcconfig"]} /* Sideload.xcconfig */;
			buildSettings = {{
{target_build_settings(entitlements=sideload_entitlements, info_plist=sideload_info)}
			}};
			name = Sideload;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{ids["project_configs"]} /* Build configuration list for PBXProject "{TARGET_NAME}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ids["debug_project"]} /* Debug */,
				{ids["release_project"]} /* Release */,
				{ids["sideload_project"]} /* Sideload */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{ids["target_configs"]} /* Build configuration list for PBXNativeTarget "{TARGET_NAME}" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ids["debug_target"]} /* Debug */,
				{ids["release_target"]} /* Release */,
				{ids["sideload_target"]} /* Sideload */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */

/* Begin XCRemoteSwiftPackageReference section */
		{ids["package"]} /* XCRemoteSwiftPackageReference "meta-wearables-dat-ios" */ = {{
			isa = XCRemoteSwiftPackageReference;
			repositoryURL = "https://github.com/meta/meta-wearables-dat-ios";
			requirement = {{
				kind = exactVersion;
				version = 1.0.0;
			}};
		}};
/* End XCRemoteSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		{ids["pkg_core"]} /* MWDATCore */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {ids["package"]} /* XCRemoteSwiftPackageReference "meta-wearables-dat-ios" */;
			productName = MWDATCore;
		}};
		{ids["pkg_camera"]} /* MWDATCamera */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {ids["package"]} /* XCRemoteSwiftPackageReference "meta-wearables-dat-ios" */;
			productName = MWDATCamera;
		}};
		{ids["pkg_mock"]} /* MWDATMockDevice */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {ids["package"]} /* XCRemoteSwiftPackageReference "meta-wearables-dat-ios" */;
			productName = MWDATMockDevice;
		}};
/* End XCSwiftPackageProductDependency section */
	}};
	rootObject = {ids["project"]} /* Project object */;
}}
"""
    (PROJECT / "project.pbxproj").write_text(pbx, encoding="utf-8")
    workspace = PROJECT / "project.xcworkspace"
    workspace.mkdir(exist_ok=True)
    (workspace / "contents.xcworkspacedata").write_text(
        """<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "self:">
   </FileRef>
</Workspace>
""",
        encoding="utf-8",
    )

    schemes = PROJECT / "xcshareddata" / "xcschemes"
    schemes.mkdir(parents=True, exist_ok=True)
    (schemes / "PreDosInspectieGlasses.xcscheme").write_text(
        scheme_xml(target_id=ids["target"], run_config="Debug", archive_config="Release"),
        encoding="utf-8",
    )
    (schemes / "PreDosInspectieGlasses-Sideload.xcscheme").write_text(
        scheme_xml(target_id=ids["target"], run_config="Sideload", archive_config="Sideload"),
        encoding="utf-8",
    )
    print(f"Generated {PROJECT} with {len(swift_files)} Swift files")


if __name__ == "__main__":
    main()
