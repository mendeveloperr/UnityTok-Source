#pragma once
// Shared between backup validation, inbox matching and the portable regression tests.
static inline int UTCanRestoreRecipients(int sameAccount, int selected, int excluded, int mode) {
    return sameAccount && selected && excluded && mode;
}
typedef enum { UTPetRejected, UTPetAccepted, UTPetUncertain } UTPetResult;
static inline int UTPetBlockRepeat(UTPetResult result) { return result != UTPetRejected; }
static inline int UTMatchChat(int hasID, int idMatch, int nameMatch) { return hasID ? idMatch : nameMatch; }
