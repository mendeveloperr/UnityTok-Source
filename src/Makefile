TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = TikTok

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = UnityTok

UnityTok_FILES = Features/UT119Stickers.m Tweak.x Features/UnityTokRuntime.x Features/UTCompanion.x \
                  UI/Components/CLDStickerPicker.m UI/Components/CLDScrollAnimPicker.m \
                  Core/CLDLogger.m \
                  Features/Debug/CLDCrashCatch.m Features/Debug/CLDAutoReport.m Features/Debug/CLDReportConsent.m Features/Debug/CLDTouchWatch.x Features/Debug/CLDUICheck.m Features/Camera/CLDColorFlash.x Features/Inbox/CLDInboxM3.x \
                  Features/Debug/CLDFollowLog.x \
                  Features/Fun/CLDParticles.x \
                  Core/CLDFiles.m \
                  Core/UTAccount.m \
                  UI/Components/CLDTileGrid.m \
                  Features/Video/CLDExactDates.x \
                  Features/Video/CLDAdaptiveUI.x \
                  Core/CLDLoc.m \
                  Core/CLDSettings.m \
                  Core/CLDRemoteConfig.m \
                  Core/CLDRebind.c \
                  Features/Guard/CLDBrandLock.m \
                  Features/Guard/CLDMachHash.c \
                  Features/Guard/CLDIntegrity.m \
                  Features/Guard/CLDVersionGate.m \
                  Theme/CLDTheme.m \
                  UI/Components/CLDLiftSubject.m \
                  Theme/CLDShapes.m \
                  UI/Components/CLDSparkChip.m \
                  UI/Components/CLDSectionArt.m \
                  UI/Components/CLDGlassPlate.m \
                  UI/Components/CLDSurfaceView.m \
                  UI/Components/CLDRowView.m \
                  UI/Components/CLDPreviewArt.m \
                  UI/Components/CLDSheet.m \
                  UI/Components/CLDPickerHost.m \
                  UI/CLDSettingsViewController.m \
                  Features/Download/CLDDownloader.m \
                  Features/Typing/CLDTypingAnim.m \
                  Features/Typing/CLDCaret.m \
                  Features/Typing/CLDDust.m \
                  Features/Ghost/CLDGhostHook.x \
                  Features/Download/CLDDownloadHUD.m \
                  Features/OLED/CLDBurnInGuard.x \
                  Features/Fonts/CLDFontHook.x \
                  Features/Avatar/CLDAvatarHook.x \
                  Features/Video/CLDFillHook.x \
                  Features/Video/CLDSeekWave.x \
                  Features/Theme/CLDAccentTint.x \
                  Features/Comments/CLDCommentTools.x \
                  Features/Like/CLDLikeMorph.x \
                  Features/M3/CLDM3Hook.x \
                  Core/UnityTokMotion.m Features/Loader/CLDMorphLoader.m \
                  Features/Loader/CLDLoaderHook.x \
                  Features/Brand/CLDBrandHook.x \
                  Features/Region/CLDRegionHook.x \
                  Features/Privacy/CLDPrivacy.x \
                  Features/Video/CLDRememberSpeed.m Features/Video/UTPlaybackSpeed.x \
                  Features/Like/CLDStoryLikeCount.x \
                  Features/Comments/CLDCommentBackground.x \
                  Features/Video/CLDBeatHaptics.x \
                  Features/Video/CLDSponsorSkip.x \
                  Features/Video/CLDSponsorAudio.m \
                  Features/Video/CLDSponsorSpeech.m \
                  UI/CLDFlagsEditor.m \
                  Features/Inbox/CLDChatLook.x Features/Inbox/CLDChatLockMenu.x \
                  Features/Video/CLDAmbient.x \
                  Features/Video/CLDAntiHDR.x \
                  Features/Video/CLDEngineAudioTap.x \
                  Features/Video/CLDStickerBubbleFix.x \
                  Features/Video/CLDScrollAnim.x Features/Video/UTFeedAppearance.x Features/Video/UTPlayback.m UI/UTScreenshotMark.m UI/UTHoliday.m UI/UTAudience.m \
                  Features/Streak/CLDStreak.m \
                  Features/Streak/CLDRuntimeScanner.m \
                  Features/Streak/CLDStreakHook.x \
                  Features/Streak/CLDStreakWake.x \
                  Features/Auth/CLDAuthFix.x \
                  Features/Auth/CLDKeychainFix.x \
                  Features/Auth/CLDBundleIdentity.x \
                  Features/Auth/CLDBundleCheck.m \
                  Hooks/CLDSettingsEntryHook.x \
                  Hooks/CLDDownloadHook.x \
                  Hooks/CLDAdHook.x \
                  Features/Fun/CLDZeroG.x \
                  Features/Fun/CLDProMotion.x \
                  Features/Fun/CLDMotionCues.x \
                  Features/Video/CLDFeedButtons.x \
                  Features/Fun/CLDKonata.x \
                  Features/Fun/CLDMotionBlur.x Features/Fun/CLDPranks.x \
                  Features/Inbox/CLDMessageTime.x \
                  UI/Components/CLDInfoCard.m \
                  UI/Components/CLDColorPicker.m \
                  UI/Components/CLDPanel.m \
                  Features/Video/CLDVideoMeta.x \
                  Features/Video/CLDRoundCovers.x \
                  Features/Inbox/CLDReadAll.x \
                  Features/Comments/CLDStickerSaver.m Features/Comments/CLDStickerPanelDownload.x \
                  Features/Inbox/CLDChatGlow.x \
                  Features/Inbox/CLDSkylightTap.x \
                  Features/Video/CLDDescInfo.x \
                  Features/M3/CLDProfileTabs.x Features/M3/CLDProfileLook.x \
                  Features/Fun/CLDExtras.x \
                  Features/Fun/CLDOwnRepost.x \
                  Features/Fonts/CLDEmojiFont.x \
                  Features/Fonts/CLDCBDT.m \
                  Features/M3/CLDFeedTopTabs.x Features/Comments/CLDCommentFlags.x Features/Fun/CLDLinkOpen.x \
                  Features/Debug/CLDSheetWatch.x \
                  Features/Debug/CLDFlex.x \
                  Features/Video/CLDProfileBannerPlay.x \
                  Features/M3/CLDHideUI.x \
                  Features/Fun/CLDMotionFX.x

UnityTok_CFLAGS = -fobjc-arc -I. -ICore -ITheme -IUI -IUI/Components -IFeatures/Download -IFeatures/OLED -IFeatures/Fonts -IFeatures/Avatar  -IFeatures/Region -IFeatures/Streak -IFeatures/Auth -IFeatures/Loader -IFeatures/Fun -IFeatures/Guard -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-const-variable -Wno-unused-but-set-variable -fvisibility=hidden -Os
UnityTok_LDFLAGS = -Wl,-dead_strip
UnityTok_FRAMEWORKS = UIKit Foundation UserNotifications QuartzCore Photos CoreTelephony Security AVFoundation CoreText UniformTypeIdentifiers PhotosUI CoreMotion ImageIO CoreVideo CoreMedia AVKit Vision CoreImage AudioToolbox Accelerate Speech LocalAuthentication

include $(THEOS_MAKE_PATH)/tweak.mk
