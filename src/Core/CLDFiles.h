// UnityTok — modified version. Original code © 2025-2026 @nebeesny («небесный»). See LICENSE and NOTICE.
// Where UnityTok keeps its files (0.58, owner: «разложи всё в папке UnityTok красиво, ничего не
// ломая»). Everything lives under Documents/UnityTok (Files → On My iPhone → UnityTok → UnityTok):
//   fonts/   imported fonts + emoji fonts        konata/  your konata picture / sound
//   import/  files you drop in to import
// Names are lowercase on purpose: the iOS file system may ignore case, and the old folder was
// already «UnityTok». Old locations (Documents/CLDFonts, Documents/CLDKonata, loose files in
// UnityTok/) move here once, on first use; old report copies are removed.
#import <Foundation/Foundation.h>

// Documents/UnityTok/<sub> (created). nil / empty sub → Documents/UnityTok itself.
NSURL *CLDFilesDir(NSString *sub);
