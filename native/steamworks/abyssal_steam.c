/*
 * Abyssal Kitchen — Native Steamworks SDK v1.65 GDExtension Bridge
 *
 * Pure C GDExtension using Godot 4.7 gdextension_interface.h and
 * Valve Steamworks SDK v1.65 C Flat API (steam_api_flat.h) via dynamic
 * loading (LoadLibraryA on Windows, dlopen on Linux/macOS).
 *
 * Design goals:
 * - Zero C++ ABI / godot-cpp dependency; clean cross-compilation with MinGW-w64.
 * - Never crashes if steam_api64.dll / libsteam_api.so is absent or Steam is
 *   offline or App ID is unconfigured.
 * - Full coverage of Steamworks core, achievements, stats, Rich Presence,
 *   Overlay pause callbacks, Steam Cloud saves, language detection, DLC,
 *   screenshots, and Steam Game Recording Timeline.
 */

#ifndef _WIN32
#define _GNU_SOURCE
#endif

#include "gdextension_interface.h"

#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#define STEAM_EXPORT __declspec(dllexport)
#define STEAM_CALL __cdecl
typedef HMODULE dynlib_t;
#else
#include <dlfcn.h>
#define STEAM_EXPORT __attribute__((visibility("default")))
#define STEAM_CALL
typedef void *dynlib_t;
#endif

/* -------------------------------------------------------------------------
 * Valve Steamworks SDK v1.65 Callback Struct Packing
 * Matches steamclientpublic.h lines 1148-1157
 * ------------------------------------------------------------------------- */
#if defined(__linux__) || defined(__APPLE__) || defined(__FreeBSD__)
#pragma pack(push, 4)
#else
#pragma pack(push, 8)
#endif

typedef struct {
    int32_t m_hSteamUser;
    int32_t m_iCallback;
    uint8_t *m_pubParam;
    int32_t m_cubParam;
} SteamCallbackMsg;

typedef struct {
    uint8_t m_bActive;
    uint8_t m_bUserInitiated;
    uint32_t m_nAppID;
    uint32_t m_dwOverlayPID;
} SteamGameOverlayActivated;

typedef struct {
    uint64_t m_nGameID;
    int32_t m_eResult;
    uint64_t m_steamIDUser;
} SteamUserStatsReceived;

typedef struct {
    uint64_t m_nGameID;
    int32_t m_eResult;
} SteamUserStatsStored;

typedef struct {
    uint64_t m_nGameID;
    uint8_t m_bGroupAchievement;
    char m_rgchAchievementName[128];
    uint32_t m_nCurProgress;
    uint32_t m_nMaxProgress;
} SteamUserAchievementStored;

#pragma pack(pop)

enum {
    CB_GAME_OVERLAY_ACTIVATED = 331,
    CB_STEAM_SHUTDOWN = 704,
    CB_USER_STATS_RECEIVED = 1101,
    CB_USER_STATS_STORED = 1102,
    CB_USER_ACHIEVEMENT_STORED = 1103,
};

/* -------------------------------------------------------------------------
 * Steamworks SDK v1.65 C Flat API Function Pointers
 * Verified directly against steam_api_flat.h & steam_api64.dll exports
 * ------------------------------------------------------------------------- */
typedef int32_t (STEAM_CALL *fn_SteamAPI_InitFlat)(char (*pOutErrMsg)[1024]);
typedef void (STEAM_CALL *fn_SteamAPI_Shutdown)(void);
typedef bool (STEAM_CALL *fn_SteamAPI_RestartAppIfNecessary)(uint32_t unOwnAppID);
typedef bool (STEAM_CALL *fn_SteamAPI_IsSteamRunning)(void);
typedef int32_t (STEAM_CALL *fn_SteamAPI_GetHSteamPipe)(void);
typedef void (STEAM_CALL *fn_SteamAPI_ManualDispatch_Init)(void);
typedef void (STEAM_CALL *fn_SteamAPI_ManualDispatch_RunFrame)(int32_t hPipe);
typedef bool (STEAM_CALL *fn_SteamAPI_ManualDispatch_GetNextCallback)(int32_t hPipe, SteamCallbackMsg *pMsg);
typedef void (STEAM_CALL *fn_SteamAPI_ManualDispatch_FreeLastCallback)(int32_t hPipe);

typedef void *(STEAM_CALL *fn_GetInterface)(void);

/* ISteamUser */
typedef bool (STEAM_CALL *fn_User_BLoggedOn)(void *self);
typedef uint64_t (STEAM_CALL *fn_User_GetSteamID)(void *self);

/* ISteamFriends */
typedef const char *(STEAM_CALL *fn_Friends_GetPersonaName)(void *self);
typedef bool (STEAM_CALL *fn_Friends_SetRichPresence)(void *self, const char *key, const char *value);
typedef void (STEAM_CALL *fn_Friends_ClearRichPresence)(void *self);
typedef void (STEAM_CALL *fn_Friends_ActivateGameOverlay)(void *self, const char *dialog);
typedef void (STEAM_CALL *fn_Friends_ActivateGameOverlayToStore)(void *self, uint32_t app_id, int32_t flag);
typedef void (STEAM_CALL *fn_Friends_ActivateGameOverlayToWebPage)(void *self, const char *url, int32_t mode);

/* ISteamUtils */
typedef uint32_t (STEAM_CALL *fn_Utils_GetAppID)(void *self);
typedef bool (STEAM_CALL *fn_Utils_IsOverlayEnabled)(void *self);
typedef bool (STEAM_CALL *fn_Utils_IsSteamInBigPictureMode)(void *self);
typedef bool (STEAM_CALL *fn_Utils_IsRunningOnSteamHardware)(void *self);
typedef const char *(STEAM_CALL *fn_Utils_GetSteamUILanguage)(void *self);
typedef void (STEAM_CALL *fn_Utils_SetOverlayNotificationPosition)(void *self, int32_t pos);

/* ISteamApps */
typedef const char *(STEAM_CALL *fn_Apps_GetCurrentGameLanguage)(void *self);
typedef bool (STEAM_CALL *fn_Apps_BIsSubscribedApp)(void *self, uint32_t app_id);
typedef bool (STEAM_CALL *fn_Apps_BIsDlcInstalled)(void *self, uint32_t app_id);
typedef int32_t (STEAM_CALL *fn_Apps_GetAppBuildId)(void *self);

/* ISteamUserStats */
typedef bool (STEAM_CALL *fn_Stats_GetAchievement)(void *self, const char *name, bool *achieved);
typedef bool (STEAM_CALL *fn_Stats_SetAchievement)(void *self, const char *name);
typedef bool (STEAM_CALL *fn_Stats_ClearAchievement)(void *self, const char *name);
typedef bool (STEAM_CALL *fn_Stats_StoreStats)(void *self);
typedef bool (STEAM_CALL *fn_Stats_GetStatInt32)(void *self, const char *name, int32_t *out_val);
typedef bool (STEAM_CALL *fn_Stats_SetStatInt32)(void *self, const char *name, int32_t val);
typedef bool (STEAM_CALL *fn_Stats_IndicateAchievementProgress)(void *self, const char *name, uint32_t cur, uint32_t max_val);
typedef uint32_t (STEAM_CALL *fn_Stats_GetNumAchievements)(void *self);

/* ISteamRemoteStorage */
typedef bool (STEAM_CALL *fn_Cloud_IsEnabledForAccount)(void *self);
typedef bool (STEAM_CALL *fn_Cloud_IsEnabledForApp)(void *self);
typedef bool (STEAM_CALL *fn_Cloud_FileWrite)(void *self, const char *file, const void *data, int32_t size);
typedef int32_t (STEAM_CALL *fn_Cloud_FileRead)(void *self, const char *file, void *data, int32_t size);
typedef bool (STEAM_CALL *fn_Cloud_FileDelete)(void *self, const char *file);
typedef bool (STEAM_CALL *fn_Cloud_FileExists)(void *self, const char *file);
typedef int32_t (STEAM_CALL *fn_Cloud_GetFileSize)(void *self, const char *file);
typedef int64_t (STEAM_CALL *fn_Cloud_GetFileTimestamp)(void *self, const char *file);
typedef bool (STEAM_CALL *fn_Cloud_GetQuota)(void *self, uint64_t *total, uint64_t *available);

/* ISteamScreenshots */
typedef void (STEAM_CALL *fn_Screenshots_Trigger)(void *self);

/* ISteamTimeline */
typedef void (STEAM_CALL *fn_Timeline_SetTooltip)(void *self, const char *desc, float delta);
typedef void (STEAM_CALL *fn_Timeline_ClearTooltip)(void *self, float delta);
typedef void (STEAM_CALL *fn_Timeline_SetGameMode)(void *self, int32_t mode);
typedef uint64_t (STEAM_CALL *fn_Timeline_AddEvent)(void *self, const char *title, const char *desc, const char *icon, uint32_t priority, float offset, int32_t clip_priority);

typedef struct {
    dynlib_t lib;
    bool loaded;
    bool initialized;
    bool manual_dispatch;

    fn_SteamAPI_InitFlat init_flat;
    fn_SteamAPI_Shutdown shutdown;
    fn_SteamAPI_RestartAppIfNecessary restart_if_needed;
    fn_SteamAPI_IsSteamRunning is_running;
    fn_SteamAPI_GetHSteamPipe get_pipe;
    fn_SteamAPI_ManualDispatch_Init md_init;
    fn_SteamAPI_ManualDispatch_RunFrame md_run_frame;
    fn_SteamAPI_ManualDispatch_GetNextCallback md_next_cb;
    fn_SteamAPI_ManualDispatch_FreeLastCallback md_free_cb;

    fn_GetInterface get_user;
    fn_GetInterface get_friends;
    fn_GetInterface get_utils;
    fn_GetInterface get_apps;
    fn_GetInterface get_stats;
    fn_GetInterface get_cloud;
    fn_GetInterface get_screenshots;
    fn_GetInterface get_timeline;

    void *user;
    void *friends;
    void *utils;
    void *apps;
    void *stats;
    void *cloud;
    void *screenshots;
    void *timeline;

    fn_User_BLoggedOn user_logged_on;
    fn_User_GetSteamID user_steam_id;

    fn_Friends_GetPersonaName friends_persona_name;
    fn_Friends_SetRichPresence friends_set_rp;
    fn_Friends_ClearRichPresence friends_clear_rp;
    fn_Friends_ActivateGameOverlay friends_overlay;
    fn_Friends_ActivateGameOverlayToStore friends_overlay_store;
    fn_Friends_ActivateGameOverlayToWebPage friends_overlay_web;

    fn_Utils_GetAppID utils_app_id;
    fn_Utils_IsOverlayEnabled utils_overlay_enabled;
    fn_Utils_IsSteamInBigPictureMode utils_big_picture;
    fn_Utils_IsRunningOnSteamHardware utils_steam_hw;
    fn_Utils_GetSteamUILanguage utils_ui_lang;
    fn_Utils_SetOverlayNotificationPosition utils_notif_pos;

    fn_Apps_GetCurrentGameLanguage apps_lang;
    fn_Apps_BIsSubscribedApp apps_subscribed;
    fn_Apps_BIsDlcInstalled apps_dlc;
    fn_Apps_GetAppBuildId apps_build_id;

    fn_Stats_GetAchievement stats_get_ach;
    fn_Stats_SetAchievement stats_set_ach;
    fn_Stats_ClearAchievement stats_clear_ach;
    fn_Stats_StoreStats stats_store;
    fn_Stats_GetStatInt32 stats_get_i32;
    fn_Stats_SetStatInt32 stats_set_i32;
    fn_Stats_IndicateAchievementProgress stats_indicate;
    fn_Stats_GetNumAchievements stats_num_ach;

    fn_Cloud_IsEnabledForAccount cloud_enabled_acct;
    fn_Cloud_IsEnabledForApp cloud_enabled_app;
    fn_Cloud_FileWrite cloud_write;
    fn_Cloud_FileRead cloud_read;
    fn_Cloud_FileDelete cloud_delete;
    fn_Cloud_FileExists cloud_exists;
    fn_Cloud_GetFileSize cloud_size;
    fn_Cloud_GetFileTimestamp cloud_timestamp;
    fn_Cloud_GetQuota cloud_quota;

    fn_Screenshots_Trigger screenshots_trigger;

    fn_Timeline_SetTooltip timeline_set_tooltip;
    fn_Timeline_ClearTooltip timeline_clear_tooltip;
    fn_Timeline_SetGameMode timeline_set_mode;
    fn_Timeline_AddEvent timeline_add_event;
} SteamState;

static SteamState g_steam;

/* -------------------------------------------------------------------------
 * Godot GDExtension Interface Pointers
 * ------------------------------------------------------------------------- */
typedef struct {
    GDExtensionClassLibraryPtr library;
    GDExtensionInterfaceStringNewWithUtf8Chars string_new_utf8;
    GDExtensionInterfaceStringToUtf8Chars string_to_utf8;
    GDExtensionInterfaceStringNameNewWithUtf8Chars string_name_new_utf8;
    GDExtensionInterfaceGetVariantFromTypeConstructor get_variant_from_type;
    GDExtensionInterfaceGetVariantToTypeConstructor get_variant_to_type;
    GDExtensionInterfaceVariantGetPtrDestructor variant_get_ptr_destructor;
    GDExtensionInterfaceVariantNewNil variant_new_nil;
    GDExtensionInterfaceObjectSetInstance object_set_instance;
    GDExtensionInterfaceClassdbConstructObject3 classdb_construct_object3;
    GDExtensionInterfaceClassdbConstructObject2 classdb_construct_object2;
    GDExtensionInterfaceClassdbRegisterExtensionClass6 classdb_register_class6;
    GDExtensionInterfaceClassdbRegisterExtensionClass4 classdb_register_class4;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod classdb_register_method;
    GDExtensionInterfaceClassdbUnregisterExtensionClass classdb_unregister_class;

    GDExtensionVariantFromTypeConstructorFunc from_bool;
    GDExtensionVariantFromTypeConstructorFunc from_int;
    GDExtensionVariantFromTypeConstructorFunc from_string;
    GDExtensionTypeFromVariantConstructorFunc to_bool;
    GDExtensionTypeFromVariantConstructorFunc to_int;
    GDExtensionTypeFromVariantConstructorFunc to_string;
    GDExtensionPtrDestructor destroy_string;
    GDExtensionPtrDestructor destroy_string_name;
} GodotAPI;

static GodotAPI g_gd;

/* Opaque handle storage safely oversized for 64-bit String / StringName. */
typedef struct { uint64_t raw[4]; } GdOpaque;

static void gd_sn_init(GdOpaque *sn, const char *text) {
    memset(sn, 0, sizeof(*sn));
    g_gd.string_name_new_utf8(sn, text);
}

static void gd_sn_free(GdOpaque *sn) {
    if (g_gd.destroy_string_name) {
        g_gd.destroy_string_name(sn);
    }
}

static void gd_str_init(GdOpaque *s, const char *text) {
    memset(s, 0, sizeof(*s));
    g_gd.string_new_utf8(s, text ? text : "");
}

static void gd_str_free(GdOpaque *s) {
    if (g_gd.destroy_string) {
        g_gd.destroy_string(s);
    }
}

static void gd_ret_bool(GDExtensionVariantPtr r_ret, bool val) {
    GDExtensionBool b = val ? 1 : 0;
    g_gd.from_bool(r_ret, &b);
}

static void gd_ret_int(GDExtensionVariantPtr r_ret, int64_t val) {
    g_gd.from_int(r_ret, &val);
}

static void gd_ret_str(GDExtensionVariantPtr r_ret, const char *text) {
    GdOpaque s;
    gd_str_init(&s, text ? text : "");
    g_gd.from_string(r_ret, &s);
    gd_str_free(&s);
}

static int64_t gd_arg_int(const GDExtensionConstVariantPtr *args, GDExtensionInt argc, int idx, int64_t fallback) {
    if (idx >= argc || !args || !args[idx]) return fallback;
    int64_t out = fallback;
    g_gd.to_int(&out, (GDExtensionVariantPtr)args[idx]);
    return out;
}

/* Allocates a null-terminated UTF-8 string; caller must free(). */
static char *gd_arg_str(const GDExtensionConstVariantPtr *args, GDExtensionInt argc, int idx) {
    if (idx >= argc || !args || !args[idx]) {
        char *empty = (char *)malloc(1);
        if (empty) empty[0] = '\0';
        return empty;
    }
    GdOpaque s;
    memset(&s, 0, sizeof(s));
    g_gd.to_string(&s, (GDExtensionVariantPtr)args[idx]);
    GDExtensionInt len = g_gd.string_to_utf8(&s, NULL, 0);
    if (len < 0) len = 0;
    char *buf = (char *)malloc((size_t)len + 1);
    if (buf) {
        if (len > 0) {
            g_gd.string_to_utf8(&s, buf, len);
        }
        buf[len] = '\0';
    }
    gd_str_free(&s);
    return buf;
}

/* -------------------------------------------------------------------------
 * Dynamic Library Loader & Steamworks Symbol Resolution
 * ------------------------------------------------------------------------- */
static void *dyn_sym(dynlib_t lib, const char *name) {
    if (!lib) return NULL;
#ifdef _WIN32
    return (void *)GetProcAddress(lib, name);
#else
    return dlsym(lib, name);
#endif
}

static void steam_try_load_library(void) {
    if (g_steam.loaded) return;

#ifdef _WIN32
    g_steam.lib = LoadLibraryA("steam_api64.dll");
    if (!g_steam.lib) {
        HMODULE self_mod = NULL;
        if (GetModuleHandleExA(
                GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                (LPCSTR)&steam_try_load_library, &self_mod)) {
            char path[MAX_PATH * 2];
            DWORD n = GetModuleFileNameA(self_mod, path, sizeof(path) - 32);
            if (n > 0 && n < sizeof(path) - 32) {
                char *slash = strrchr(path, '\\');
                if (!slash) slash = strrchr(path, '/');
                if (slash) {
                    strcpy(slash + 1, "steam_api64.dll");
                    g_steam.lib = LoadLibraryA(path);
                }
            }
        }
    }
#else
    const char *libname =
#ifdef __APPLE__
        "libsteam_api.dylib";
#else
        "libsteam_api.so";
#endif
    Dl_info dli;
    if (dladdr((void *)&steam_try_load_library, &dli) && dli.dli_fname) {
        char path[4096];
        strncpy(path, dli.dli_fname, sizeof(path) - 64);
        path[sizeof(path) - 64] = '\0';
        char *slash = strrchr(path, '/');
        if (slash) {
            strcpy(slash + 1, libname);
            g_steam.lib = dlopen(path, RTLD_NOW | RTLD_LOCAL);
        }
    }
    if (!g_steam.lib) {
        g_steam.lib = dlopen(libname, RTLD_NOW | RTLD_LOCAL);
    }
#endif

    if (!g_steam.lib) return;

    g_steam.init_flat = (fn_SteamAPI_InitFlat)dyn_sym(g_steam.lib, "SteamAPI_InitFlat");
    g_steam.shutdown = (fn_SteamAPI_Shutdown)dyn_sym(g_steam.lib, "SteamAPI_Shutdown");
    g_steam.restart_if_needed = (fn_SteamAPI_RestartAppIfNecessary)dyn_sym(g_steam.lib, "SteamAPI_RestartAppIfNecessary");
    g_steam.is_running = (fn_SteamAPI_IsSteamRunning)dyn_sym(g_steam.lib, "SteamAPI_IsSteamRunning");
    g_steam.get_pipe = (fn_SteamAPI_GetHSteamPipe)dyn_sym(g_steam.lib, "SteamAPI_GetHSteamPipe");
    g_steam.md_init = (fn_SteamAPI_ManualDispatch_Init)dyn_sym(g_steam.lib, "SteamAPI_ManualDispatch_Init");
    g_steam.md_run_frame = (fn_SteamAPI_ManualDispatch_RunFrame)dyn_sym(g_steam.lib, "SteamAPI_ManualDispatch_RunFrame");
    g_steam.md_next_cb = (fn_SteamAPI_ManualDispatch_GetNextCallback)dyn_sym(g_steam.lib, "SteamAPI_ManualDispatch_GetNextCallback");
    g_steam.md_free_cb = (fn_SteamAPI_ManualDispatch_FreeLastCallback)dyn_sym(g_steam.lib, "SteamAPI_ManualDispatch_FreeLastCallback");

    g_steam.get_user = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamUser_v023");
    g_steam.get_friends = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamFriends_v018");
    g_steam.get_utils = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamUtils_v011");
    g_steam.get_apps = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamApps_v009");
    g_steam.get_stats = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamUserStats_v013");
    g_steam.get_cloud = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamRemoteStorage_v016");
    g_steam.get_screenshots = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamScreenshots_v003");
    g_steam.get_timeline = (fn_GetInterface)dyn_sym(g_steam.lib, "SteamAPI_SteamTimeline_v004");

    g_steam.user_logged_on = (fn_User_BLoggedOn)dyn_sym(g_steam.lib, "SteamAPI_ISteamUser_BLoggedOn");
    g_steam.user_steam_id = (fn_User_GetSteamID)dyn_sym(g_steam.lib, "SteamAPI_ISteamUser_GetSteamID");

    g_steam.friends_persona_name = (fn_Friends_GetPersonaName)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_GetPersonaName");
    g_steam.friends_set_rp = (fn_Friends_SetRichPresence)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_SetRichPresence");
    g_steam.friends_clear_rp = (fn_Friends_ClearRichPresence)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_ClearRichPresence");
    g_steam.friends_overlay = (fn_Friends_ActivateGameOverlay)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_ActivateGameOverlay");
    g_steam.friends_overlay_store = (fn_Friends_ActivateGameOverlayToStore)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_ActivateGameOverlayToStore");
    g_steam.friends_overlay_web = (fn_Friends_ActivateGameOverlayToWebPage)dyn_sym(g_steam.lib, "SteamAPI_ISteamFriends_ActivateGameOverlayToWebPage");

    g_steam.utils_app_id = (fn_Utils_GetAppID)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_GetAppID");
    g_steam.utils_overlay_enabled = (fn_Utils_IsOverlayEnabled)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_IsOverlayEnabled");
    g_steam.utils_big_picture = (fn_Utils_IsSteamInBigPictureMode)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_IsSteamInBigPictureMode");
    g_steam.utils_steam_hw = (fn_Utils_IsRunningOnSteamHardware)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_IsRunningOnSteamHardware");
    g_steam.utils_ui_lang = (fn_Utils_GetSteamUILanguage)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_GetSteamUILanguage");
    g_steam.utils_notif_pos = (fn_Utils_SetOverlayNotificationPosition)dyn_sym(g_steam.lib, "SteamAPI_ISteamUtils_SetOverlayNotificationPosition");

    g_steam.apps_lang = (fn_Apps_GetCurrentGameLanguage)dyn_sym(g_steam.lib, "SteamAPI_ISteamApps_GetCurrentGameLanguage");
    g_steam.apps_subscribed = (fn_Apps_BIsSubscribedApp)dyn_sym(g_steam.lib, "SteamAPI_ISteamApps_BIsSubscribedApp");
    g_steam.apps_dlc = (fn_Apps_BIsDlcInstalled)dyn_sym(g_steam.lib, "SteamAPI_ISteamApps_BIsDlcInstalled");
    g_steam.apps_build_id = (fn_Apps_GetAppBuildId)dyn_sym(g_steam.lib, "SteamAPI_ISteamApps_GetAppBuildId");

    g_steam.stats_get_ach = (fn_Stats_GetAchievement)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_GetAchievement");
    g_steam.stats_set_ach = (fn_Stats_SetAchievement)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_SetAchievement");
    g_steam.stats_clear_ach = (fn_Stats_ClearAchievement)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_ClearAchievement");
    g_steam.stats_store = (fn_Stats_StoreStats)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_StoreStats");
    g_steam.stats_get_i32 = (fn_Stats_GetStatInt32)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_GetStatInt32");
    g_steam.stats_set_i32 = (fn_Stats_SetStatInt32)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_SetStatInt32");
    g_steam.stats_indicate = (fn_Stats_IndicateAchievementProgress)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_IndicateAchievementProgress");
    g_steam.stats_num_ach = (fn_Stats_GetNumAchievements)dyn_sym(g_steam.lib, "SteamAPI_ISteamUserStats_GetNumAchievements");

    g_steam.cloud_enabled_acct = (fn_Cloud_IsEnabledForAccount)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_IsCloudEnabledForAccount");
    g_steam.cloud_enabled_app = (fn_Cloud_IsEnabledForApp)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_IsCloudEnabledForApp");
    g_steam.cloud_write = (fn_Cloud_FileWrite)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_FileWrite");
    g_steam.cloud_read = (fn_Cloud_FileRead)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_FileRead");
    g_steam.cloud_delete = (fn_Cloud_FileDelete)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_FileDelete");
    g_steam.cloud_exists = (fn_Cloud_FileExists)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_FileExists");
    g_steam.cloud_size = (fn_Cloud_GetFileSize)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_GetFileSize");
    g_steam.cloud_timestamp = (fn_Cloud_GetFileTimestamp)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_GetFileTimestamp");
    g_steam.cloud_quota = (fn_Cloud_GetQuota)dyn_sym(g_steam.lib, "SteamAPI_ISteamRemoteStorage_GetQuota");

    g_steam.screenshots_trigger = (fn_Screenshots_Trigger)dyn_sym(g_steam.lib, "SteamAPI_ISteamScreenshots_TriggerScreenshot");

    g_steam.timeline_set_tooltip = (fn_Timeline_SetTooltip)dyn_sym(g_steam.lib, "SteamAPI_ISteamTimeline_SetTimelineTooltip");
    g_steam.timeline_clear_tooltip = (fn_Timeline_ClearTooltip)dyn_sym(g_steam.lib, "SteamAPI_ISteamTimeline_ClearTimelineTooltip");
    g_steam.timeline_set_mode = (fn_Timeline_SetGameMode)dyn_sym(g_steam.lib, "SteamAPI_ISteamTimeline_SetTimelineGameMode");
    g_steam.timeline_add_event = (fn_Timeline_AddEvent)dyn_sym(g_steam.lib, "SteamAPI_ISteamTimeline_AddInstantaneousTimelineEvent");

    g_steam.loaded = (g_steam.init_flat != NULL && g_steam.shutdown != NULL);
}

static void steam_cache_interfaces(void) {
    g_steam.user = g_steam.get_user ? g_steam.get_user() : NULL;
    g_steam.friends = g_steam.get_friends ? g_steam.get_friends() : NULL;
    g_steam.utils = g_steam.get_utils ? g_steam.get_utils() : NULL;
    g_steam.apps = g_steam.get_apps ? g_steam.get_apps() : NULL;
    g_steam.stats = g_steam.get_stats ? g_steam.get_stats() : NULL;
    g_steam.cloud = g_steam.get_cloud ? g_steam.get_cloud() : NULL;
    g_steam.screenshots = g_steam.get_screenshots ? g_steam.get_screenshots() : NULL;
    g_steam.timeline = g_steam.get_timeline ? g_steam.get_timeline() : NULL;
}

static void steam_clear_interfaces(void) {
    g_steam.user = NULL;
    g_steam.friends = NULL;
    g_steam.utils = NULL;
    g_steam.apps = NULL;
    g_steam.stats = NULL;
    g_steam.cloud = NULL;
    g_steam.screenshots = NULL;
    g_steam.timeline = NULL;
}

/* -------------------------------------------------------------------------
 * Small String Buffer, JSON Escaping, and Base64 Utilities
 * ------------------------------------------------------------------------- */
typedef struct {
    char *data;
    size_t len;
    size_t cap;
} StrBuf;

static void sb_reserve(StrBuf *sb, size_t extra) {
    if (sb->len + extra + 1 <= sb->cap) return;
    size_t ncap = sb->cap ? sb->cap * 2 : 256;
    while (ncap < sb->len + extra + 1) ncap *= 2;
    char *nd = (char *)realloc(sb->data, ncap);
    if (!nd) return;
    sb->data = nd;
    sb->cap = ncap;
}

static void sb_append_n(StrBuf *sb, const char *s, size_t n) {
    if (!s || n == 0) return;
    sb_reserve(sb, n);
    if (!sb->data) return;
    memcpy(sb->data + sb->len, s, n);
    sb->len += n;
    sb->data[sb->len] = '\0';
}

static void sb_append(StrBuf *sb, const char *s) {
    if (s) sb_append_n(sb, s, strlen(s));
}

static void sb_append_json_str(StrBuf *sb, const char *s) {
    sb_append_n(sb, "\"", 1);
    if (s) {
        for (const unsigned char *p = (const unsigned char *)s; *p; ++p) {
            unsigned char c = *p;
            if (c == '"') sb_append_n(sb, "\\\"", 2);
            else if (c == '\\') sb_append_n(sb, "\\\\", 2);
            else if (c == '\n') sb_append_n(sb, "\\n", 2);
            else if (c == '\r') sb_append_n(sb, "\\r", 2);
            else if (c == '\t') sb_append_n(sb, "\\t", 2);
            else if (c < 0x20) {
                char esc[8];
                snprintf(esc, sizeof(esc), "\\u%04x", (unsigned int)c);
                sb_append(sb, esc);
            } else {
                sb_append_n(sb, (const char *)p, 1);
            }
        }
    }
    sb_append_n(sb, "\"", 1);
}

static const char B64_ENC[65] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static char *b64_encode(const uint8_t *in, size_t len) {
    size_t out_len = ((len + 2) / 3) * 4;
    char *out = (char *)malloc(out_len + 1);
    if (!out) return NULL;
    size_t i = 0, o = 0;
    while (i < len) {
        uint32_t a = i < len ? in[i++] : 0;
        uint32_t b = i < len ? in[i++] : 0;
        uint32_t c = i < len ? in[i++] : 0;
        uint32_t triple = (a << 16) | (b << 8) | c;
        out[o++] = B64_ENC[(triple >> 18) & 0x3F];
        out[o++] = B64_ENC[(triple >> 12) & 0x3F];
        out[o++] = B64_ENC[(triple >> 6) & 0x3F];
        out[o++] = B64_ENC[triple & 0x3F];
    }
    size_t rem = len % 3;
    if (rem == 1) { out[out_len - 2] = '='; out[out_len - 1] = '='; }
    else if (rem == 2) { out[out_len - 1] = '='; }
    out[out_len] = '\0';
    return out;
}

static int b64_val(unsigned char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '+') return 62;
    if (c == '/') return 63;
    return -1;
}

static uint8_t *b64_decode(const char *in, size_t *out_len) {
    *out_len = 0;
    if (!in) return NULL;
    size_t in_len = strlen(in);
    uint8_t *out = (uint8_t *)malloc((in_len / 4) * 3 + 4);
    if (!out) return NULL;
    uint32_t buf = 0;
    int bits = 0;
    size_t o = 0;
    for (size_t i = 0; i < in_len; ++i) {
        unsigned char c = (unsigned char)in[i];
        if (c == '=') break;
        int v = b64_val(c);
        if (v < 0) continue;
        buf = (buf << 6) | (uint32_t)v;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            out[o++] = (uint8_t)((buf >> bits) & 0xFF);
        }
    }
    *out_len = o;
    return out;
}

/* -------------------------------------------------------------------------
 * Bound Class Methods on AbyssalSteamBridge
 * ------------------------------------------------------------------------- */
#define METHOD_FN(name) \
    static void m_##name(void *ud, GDExtensionClassInstancePtr inst, \
        const GDExtensionConstVariantPtr *args, GDExtensionInt argc, \
        GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err)

METHOD_FN(is_library_loaded) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    steam_try_load_library();
    gd_ret_bool(r_ret, g_steam.loaded);
}

METHOD_FN(get_sdk_version) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_str(r_ret, "1.65");
}

METHOD_FN(restart_app_if_necessary) {
    (void)ud; (void)inst; (void)r_err;
    int64_t app_id = gd_arg_int(args, argc, 0, 0);
    if (app_id <= 0 || app_id > 0xFFFFFFFFLL) {
        gd_ret_bool(r_ret, false);
        return;
    }
    steam_try_load_library();
    if (!g_steam.loaded || !g_steam.restart_if_needed) {
        gd_ret_bool(r_ret, false);
        return;
    }
    gd_ret_bool(r_ret, g_steam.restart_if_needed((uint32_t)app_id));
}

METHOD_FN(init_steam) {
    (void)ud; (void)inst; (void)r_err;
    int64_t req_app_id = gd_arg_int(args, argc, 0, 0);
    steam_try_load_library();

    StrBuf sb = {0};
    if (!g_steam.loaded) {
        sb_append(&sb, "{\"ok\":false,\"code\":-1,\"error\":\"steam_api library not found\",\"app_id\":0}");
        gd_ret_str(r_ret, sb.data);
        free(sb.data);
        return;
    }

    if (g_steam.initialized) {
        uint32_t cur = (g_steam.utils && g_steam.utils_app_id) ? g_steam.utils_app_id(g_steam.utils) : (uint32_t)req_app_id;
        char tmp[128];
        snprintf(tmp, sizeof(tmp), "{\"ok\":true,\"code\":0,\"error\":\"\",\"app_id\":%u}", cur);
        gd_ret_str(r_ret, tmp);
        return;
    }

    if (req_app_id > 0 && req_app_id <= 0xFFFFFFFFLL) {
        char id_str[32];
        snprintf(id_str, sizeof(id_str), "%u", (uint32_t)req_app_id);
#ifdef _WIN32
        char existing[32];
        if (GetEnvironmentVariableA("SteamAppId", existing, sizeof(existing)) == 0) {
            SetEnvironmentVariableA("SteamAppId", id_str);
            _putenv_s("SteamAppId", id_str);
        }
        if (GetEnvironmentVariableA("SteamGameId", existing, sizeof(existing)) == 0) {
            SetEnvironmentVariableA("SteamGameId", id_str);
            _putenv_s("SteamGameId", id_str);
        }
#else
        setenv("SteamAppId", id_str, 0);
        setenv("SteamGameId", id_str, 0);
#endif
    }

    char err_msg[1024];
    memset(err_msg, 0, sizeof(err_msg));
    int32_t rc = g_steam.init_flat(&err_msg);
    if (rc == 0) {
        g_steam.initialized = true;
        if (g_steam.md_init && g_steam.md_run_frame && g_steam.md_next_cb && g_steam.md_free_cb && g_steam.get_pipe) {
            g_steam.md_init();
            g_steam.manual_dispatch = true;
        }
        steam_cache_interfaces();
    }

    uint32_t actual_id = (g_steam.initialized && g_steam.utils && g_steam.utils_app_id)
        ? g_steam.utils_app_id(g_steam.utils) : 0;

    char hdr[96];
    snprintf(hdr, sizeof(hdr), "{\"ok\":%s,\"code\":%d,\"error\":", rc == 0 ? "true" : "false", (int)rc);
    sb_append(&sb, hdr);
    sb_append_json_str(&sb, err_msg);
    char tail[48];
    snprintf(tail, sizeof(tail), ",\"app_id\":%u}", actual_id);
    sb_append(&sb, tail);
    gd_ret_str(r_ret, sb.data ? sb.data : "{\"ok\":false,\"code\":-2,\"error\":\"oom\",\"app_id\":0}");
    free(sb.data);
}

METHOD_FN(shutdown_steam) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    if (g_steam.initialized && g_steam.shutdown) {
        g_steam.shutdown();
    }
    g_steam.initialized = false;
    g_steam.manual_dispatch = false;
    steam_clear_interfaces();
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(is_initialized) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_bool(r_ret, g_steam.initialized);
}

METHOD_FN(is_steam_running) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    steam_try_load_library();
    gd_ret_bool(r_ret, g_steam.loaded && g_steam.is_running ? g_steam.is_running() : false);
}

METHOD_FN(poll_callbacks) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    if (!g_steam.initialized || !g_steam.manual_dispatch) {
        gd_ret_str(r_ret, "[]");
        return;
    }
    int32_t pipe = g_steam.get_pipe();
    if (pipe == 0) {
        gd_ret_str(r_ret, "[]");
        return;
    }
    g_steam.md_run_frame(pipe);

    StrBuf sb = {0};
    sb_append_n(&sb, "[", 1);
    int count = 0;
    SteamCallbackMsg msg;
    memset(&msg, 0, sizeof(msg));

    while (g_steam.md_next_cb(pipe, &msg)) {
        char item[256];
        if (msg.m_iCallback == CB_GAME_OVERLAY_ACTIVATED && msg.m_pubParam && msg.m_cubParam >= (int32_t)sizeof(SteamGameOverlayActivated)) {
            const SteamGameOverlayActivated *ov = (const SteamGameOverlayActivated *)msg.m_pubParam;
            if (count++ > 0) sb_append_n(&sb, ",", 1);
            snprintf(item, sizeof(item), "{\"type\":\"overlay\",\"active\":%s,\"user_initiated\":%s}",
                ov->m_bActive ? "true" : "false", ov->m_bUserInitiated ? "true" : "false");
            sb_append(&sb, item);
        } else if (msg.m_iCallback == CB_USER_STATS_RECEIVED && msg.m_pubParam && msg.m_cubParam >= (int32_t)sizeof(SteamUserStatsReceived)) {
            const SteamUserStatsReceived *st = (const SteamUserStatsReceived *)msg.m_pubParam;
            if (count++ > 0) sb_append_n(&sb, ",", 1);
            snprintf(item, sizeof(item), "{\"type\":\"stats_received\",\"result\":%d}", (int)st->m_eResult);
            sb_append(&sb, item);
        } else if (msg.m_iCallback == CB_USER_STATS_STORED && msg.m_pubParam && msg.m_cubParam >= (int32_t)sizeof(SteamUserStatsStored)) {
            const SteamUserStatsStored *st = (const SteamUserStatsStored *)msg.m_pubParam;
            if (count++ > 0) sb_append_n(&sb, ",", 1);
            snprintf(item, sizeof(item), "{\"type\":\"stats_stored\",\"result\":%d}", (int)st->m_eResult);
            sb_append(&sb, item);
        } else if (msg.m_iCallback == CB_USER_ACHIEVEMENT_STORED && msg.m_pubParam && msg.m_cubParam >= (int32_t)sizeof(SteamUserAchievementStored)) {
            const SteamUserAchievementStored *ac = (const SteamUserAchievementStored *)msg.m_pubParam;
            if (count++ > 0) sb_append_n(&sb, ",", 1);
            sb_append(&sb, "{\"type\":\"achievement_stored\",\"name\":");
            char safe_name[129];
            memcpy(safe_name, ac->m_rgchAchievementName, 128);
            safe_name[128] = '\0';
            sb_append_json_str(&sb, safe_name);
            snprintf(item, sizeof(item), ",\"cur\":%u,\"max\":%u}", ac->m_nCurProgress, ac->m_nMaxProgress);
            sb_append(&sb, item);
        } else if (msg.m_iCallback == CB_STEAM_SHUTDOWN) {
            if (count++ > 0) sb_append_n(&sb, ",", 1);
            sb_append(&sb, "{\"type\":\"shutdown\"}");
        }
        g_steam.md_free_cb(pipe);
    }

    sb_append_n(&sb, "]", 1);
    gd_ret_str(r_ret, sb.data ? sb.data : "[]");
    free(sb.data);
}

METHOD_FN(get_app_id) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    uint32_t id = (g_steam.initialized && g_steam.utils && g_steam.utils_app_id) ? g_steam.utils_app_id(g_steam.utils) : 0;
    gd_ret_int(r_ret, (int64_t)id);
}

METHOD_FN(get_app_build_id) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    int32_t bid = (g_steam.initialized && g_steam.apps && g_steam.apps_build_id) ? g_steam.apps_build_id(g_steam.apps) : 0;
    gd_ret_int(r_ret, (int64_t)bid);
}

METHOD_FN(get_steam_id) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    if (!g_steam.initialized || !g_steam.user || !g_steam.user_steam_id) {
        gd_ret_str(r_ret, "");
        return;
    }
    char buf[32];
    snprintf(buf, sizeof(buf), "%llu", (unsigned long long)g_steam.user_steam_id(g_steam.user));
    gd_ret_str(r_ret, buf);
}

METHOD_FN(is_logged_on) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_bool(r_ret, g_steam.initialized && g_steam.user && g_steam.user_logged_on ? g_steam.user_logged_on(g_steam.user) : false);
}

METHOD_FN(get_persona_name) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    const char *name = (g_steam.initialized && g_steam.friends && g_steam.friends_persona_name)
        ? g_steam.friends_persona_name(g_steam.friends) : "";
    gd_ret_str(r_ret, name ? name : "");
}

METHOD_FN(get_current_game_language) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    const char *lang = (g_steam.initialized && g_steam.apps && g_steam.apps_lang)
        ? g_steam.apps_lang(g_steam.apps) : "";
    gd_ret_str(r_ret, lang ? lang : "");
}

METHOD_FN(get_steam_ui_language) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    const char *lang = (g_steam.initialized && g_steam.utils && g_steam.utils_ui_lang)
        ? g_steam.utils_ui_lang(g_steam.utils) : "";
    gd_ret_str(r_ret, lang ? lang : "");
}

METHOD_FN(is_dlc_installed) {
    (void)ud; (void)inst; (void)r_err;
    int64_t dlc_id = gd_arg_int(args, argc, 0, 0);
    bool ok = (dlc_id > 0 && g_steam.initialized && g_steam.apps && g_steam.apps_dlc)
        ? g_steam.apps_dlc(g_steam.apps, (uint32_t)dlc_id) : false;
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(is_subscribed_app) {
    (void)ud; (void)inst; (void)r_err;
    int64_t app_id = gd_arg_int(args, argc, 0, 0);
    bool ok = (app_id > 0 && g_steam.initialized && g_steam.apps && g_steam.apps_subscribed)
        ? g_steam.apps_subscribed(g_steam.apps, (uint32_t)app_id) : false;
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(is_overlay_enabled) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_bool(r_ret, g_steam.initialized && g_steam.utils && g_steam.utils_overlay_enabled ? g_steam.utils_overlay_enabled(g_steam.utils) : false);
}

METHOD_FN(is_big_picture) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_bool(r_ret, g_steam.initialized && g_steam.utils && g_steam.utils_big_picture ? g_steam.utils_big_picture(g_steam.utils) : false);
}

METHOD_FN(is_steam_hardware) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    gd_ret_bool(r_ret, g_steam.initialized && g_steam.utils && g_steam.utils_steam_hw ? g_steam.utils_steam_hw(g_steam.utils) : false);
}

METHOD_FN(set_overlay_notification_position) {
    (void)ud; (void)inst; (void)r_err;
    int64_t pos = gd_arg_int(args, argc, 0, 3);
    if (g_steam.initialized && g_steam.utils && g_steam.utils_notif_pos) {
        g_steam.utils_notif_pos(g_steam.utils, (int32_t)pos);
    }
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(set_achievement) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    bool ok = (name && name[0] && g_steam.initialized && g_steam.stats && g_steam.stats_set_ach)
        ? g_steam.stats_set_ach(g_steam.stats, name) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(get_achievement) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    bool achieved = false;
    bool ok = (name && name[0] && g_steam.initialized && g_steam.stats && g_steam.stats_get_ach)
        ? g_steam.stats_get_ach(g_steam.stats, name, &achieved) : false;
    free(name);
    gd_ret_bool(r_ret, ok && achieved);
}

METHOD_FN(clear_achievement) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    bool ok = (name && name[0] && g_steam.initialized && g_steam.stats && g_steam.stats_clear_ach)
        ? g_steam.stats_clear_ach(g_steam.stats, name) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(indicate_achievement_progress) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    int64_t cur = gd_arg_int(args, argc, 1, 0);
    int64_t max_v = gd_arg_int(args, argc, 2, 1);
    bool ok = (name && name[0] && cur >= 0 && max_v > 0 && g_steam.initialized && g_steam.stats && g_steam.stats_indicate)
        ? g_steam.stats_indicate(g_steam.stats, name, (uint32_t)cur, (uint32_t)max_v) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(set_stat_int) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    int64_t val = gd_arg_int(args, argc, 1, 0);
    bool ok = (name && name[0] && g_steam.initialized && g_steam.stats && g_steam.stats_set_i32)
        ? g_steam.stats_set_i32(g_steam.stats, name, (int32_t)val) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(get_stat_int) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    int32_t val = 0;
    if (name && name[0] && g_steam.initialized && g_steam.stats && g_steam.stats_get_i32) {
        g_steam.stats_get_i32(g_steam.stats, name, &val);
    }
    free(name);
    gd_ret_int(r_ret, (int64_t)val);
}

METHOD_FN(store_stats) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    bool ok = (g_steam.initialized && g_steam.stats && g_steam.stats_store)
        ? g_steam.stats_store(g_steam.stats) : false;
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(set_rich_presence) {
    (void)ud; (void)inst; (void)r_err;
    char *key = gd_arg_str(args, argc, 0);
    char *val = gd_arg_str(args, argc, 1);
    bool ok = (key && key[0] && g_steam.initialized && g_steam.friends && g_steam.friends_set_rp)
        ? g_steam.friends_set_rp(g_steam.friends, key, val ? val : "") : false;
    free(key);
    free(val);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(clear_rich_presence) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    if (g_steam.initialized && g_steam.friends && g_steam.friends_clear_rp) {
        g_steam.friends_clear_rp(g_steam.friends);
    }
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(activate_overlay) {
    (void)ud; (void)inst; (void)r_err;
    char *dialog = gd_arg_str(args, argc, 0);
    if (g_steam.initialized && g_steam.friends && g_steam.friends_overlay) {
        g_steam.friends_overlay(g_steam.friends, dialog ? dialog : "");
    }
    free(dialog);
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(activate_overlay_store) {
    (void)ud; (void)inst; (void)r_err;
    int64_t app_id = gd_arg_int(args, argc, 0, 0);
    if (app_id > 0 && g_steam.initialized && g_steam.friends && g_steam.friends_overlay_store) {
        g_steam.friends_overlay_store(g_steam.friends, (uint32_t)app_id, 0);
    }
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(is_cloud_enabled) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    bool ok = (g_steam.initialized && g_steam.cloud && g_steam.cloud_enabled_acct && g_steam.cloud_enabled_app)
        ? (g_steam.cloud_enabled_acct(g_steam.cloud) && g_steam.cloud_enabled_app(g_steam.cloud)) : false;
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(cloud_file_exists) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    bool ok = (name && name[0] && g_steam.initialized && g_steam.cloud && g_steam.cloud_exists)
        ? g_steam.cloud_exists(g_steam.cloud, name) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(cloud_file_timestamp) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    int64_t ts = (name && name[0] && g_steam.initialized && g_steam.cloud && g_steam.cloud_timestamp)
        ? g_steam.cloud_timestamp(g_steam.cloud, name) : 0;
    free(name);
    gd_ret_int(r_ret, ts);
}

METHOD_FN(cloud_file_size) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    int32_t sz = (name && name[0] && g_steam.initialized && g_steam.cloud && g_steam.cloud_size)
        ? g_steam.cloud_size(g_steam.cloud, name) : 0;
    free(name);
    gd_ret_int(r_ret, (int64_t)sz);
}

METHOD_FN(cloud_file_write_base64) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    char *b64 = gd_arg_str(args, argc, 1);
    bool ok = false;
    if (name && name[0] && b64 && g_steam.initialized && g_steam.cloud && g_steam.cloud_write) {
        size_t nbytes = 0;
        uint8_t *raw = b64_decode(b64, &nbytes);
        if (raw && nbytes <= 100 * 1024 * 1024) {
            ok = g_steam.cloud_write(g_steam.cloud, name, raw, (int32_t)nbytes);
        }
        free(raw);
    }
    free(name);
    free(b64);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(cloud_file_read_base64) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    if (!name || !name[0] || !g_steam.initialized || !g_steam.cloud || !g_steam.cloud_size || !g_steam.cloud_read) {
        free(name);
        gd_ret_str(r_ret, "");
        return;
    }
    int32_t sz = g_steam.cloud_size(g_steam.cloud, name);
    if (sz <= 0 || sz > 100 * 1024 * 1024) {
        free(name);
        gd_ret_str(r_ret, "");
        return;
    }
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    if (!buf) {
        free(name);
        gd_ret_str(r_ret, "");
        return;
    }
    int32_t got = g_steam.cloud_read(g_steam.cloud, name, buf, sz);
    free(name);
    if (got <= 0) {
        free(buf);
        gd_ret_str(r_ret, "");
        return;
    }
    char *b64 = b64_encode(buf, (size_t)got);
    free(buf);
    gd_ret_str(r_ret, b64 ? b64 : "");
    free(b64);
}

METHOD_FN(cloud_file_delete) {
    (void)ud; (void)inst; (void)r_err;
    char *name = gd_arg_str(args, argc, 0);
    bool ok = (name && name[0] && g_steam.initialized && g_steam.cloud && g_steam.cloud_delete)
        ? g_steam.cloud_delete(g_steam.cloud, name) : false;
    free(name);
    gd_ret_bool(r_ret, ok);
}

METHOD_FN(cloud_get_quota) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    uint64_t total = 0, avail = 0;
    bool ok = (g_steam.initialized && g_steam.cloud && g_steam.cloud_quota)
        ? g_steam.cloud_quota(g_steam.cloud, &total, &avail) : false;
    char buf[128];
    snprintf(buf, sizeof(buf), "{\"ok\":%s,\"total\":%llu,\"available\":%llu}",
        ok ? "true" : "false", (unsigned long long)total, (unsigned long long)avail);
    gd_ret_str(r_ret, buf);
}

METHOD_FN(trigger_screenshot) {
    (void)ud; (void)inst; (void)args; (void)argc; (void)r_err;
    if (g_steam.initialized && g_steam.screenshots && g_steam.screenshots_trigger) {
        g_steam.screenshots_trigger(g_steam.screenshots);
    }
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(timeline_set_game_mode) {
    (void)ud; (void)inst; (void)r_err;
    int64_t mode = gd_arg_int(args, argc, 0, 1);
    if (g_steam.initialized && g_steam.timeline && g_steam.timeline_set_mode) {
        g_steam.timeline_set_mode(g_steam.timeline, (int32_t)mode);
    }
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(timeline_set_tooltip) {
    (void)ud; (void)inst; (void)r_err;
    char *desc = gd_arg_str(args, argc, 0);
    if (g_steam.initialized && g_steam.timeline) {
        if (desc && desc[0] && g_steam.timeline_set_tooltip) {
            g_steam.timeline_set_tooltip(g_steam.timeline, desc, 0.0f);
        } else if (g_steam.timeline_clear_tooltip) {
            g_steam.timeline_clear_tooltip(g_steam.timeline, 0.0f);
        }
    }
    free(desc);
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

METHOD_FN(timeline_add_event) {
    (void)ud; (void)inst; (void)r_err;
    char *title = gd_arg_str(args, argc, 0);
    char *desc = gd_arg_str(args, argc, 1);
    char *icon = gd_arg_str(args, argc, 2);
    int64_t priority = gd_arg_int(args, argc, 3, 50);
    if (g_steam.initialized && g_steam.timeline && g_steam.timeline_add_event && title && title[0]) {
        g_steam.timeline_add_event(
            g_steam.timeline,
            title,
            desc ? desc : "",
            (icon && icon[0]) ? icon : "steam_marker",
            (uint32_t)(priority < 0 ? 0 : priority),
            0.0f,
            2 /* k_ETimelineEventClipPriority_Standard */
        );
    }
    free(title);
    free(desc);
    free(icon);
    if (r_ret) g_gd.variant_new_nil(r_ret);
}

/* -------------------------------------------------------------------------
 * Class Registration & Lifecycle
 * ------------------------------------------------------------------------- */
typedef struct {
    int placeholder;
} BridgeInstance;

static GDExtensionObjectPtr bridge_create(void *userdata, GDExtensionBool notify_postinit) {
    (void)userdata;
    (void)notify_postinit;
    GdOpaque parent_sn, class_sn;
    gd_sn_init(&parent_sn, "RefCounted");
    gd_sn_init(&class_sn, "AbyssalSteamBridge");

    GDExtensionObjectPtr obj = g_gd.classdb_construct_object3
        ? g_gd.classdb_construct_object3(&parent_sn)
        : g_gd.classdb_construct_object2(&parent_sn);

    BridgeInstance *self = (BridgeInstance *)calloc(1, sizeof(BridgeInstance));
    g_gd.object_set_instance(obj, &class_sn, self);

    gd_sn_free(&class_sn);
    gd_sn_free(&parent_sn);
    return obj;
}

static void bridge_free(void *userdata, GDExtensionClassInstancePtr instance) {
    (void)userdata;
    free(instance);
}

static void register_method(
    const GdOpaque *class_sn,
    const char *method_name,
    GDExtensionClassMethodCall call_fn,
    bool has_ret,
    GDExtensionVariantType ret_type,
    uint32_t argc,
    const GDExtensionVariantType *arg_types
) {
    GdOpaque mname, empty_sn, empty_str;
    gd_sn_init(&mname, method_name);
    gd_sn_init(&empty_sn, "");
    gd_str_init(&empty_str, "");

    GDExtensionPropertyInfo ret_info;
    memset(&ret_info, 0, sizeof(ret_info));
    ret_info.type = ret_type;
    ret_info.name = &empty_sn;
    ret_info.class_name = &empty_sn;
    ret_info.hint_string = &empty_str;

    GDExtensionPropertyInfo arg_infos[8];
    GDExtensionClassMethodArgumentMetadata arg_meta[8];
    for (uint32_t i = 0; i < argc && i < 8; ++i) {
        memset(&arg_infos[i], 0, sizeof(arg_infos[i]));
        arg_infos[i].type = arg_types[i];
        arg_infos[i].name = &empty_sn;
        arg_infos[i].class_name = &empty_sn;
        arg_infos[i].hint_string = &empty_str;
        arg_meta[i] = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    }

    GDExtensionClassMethodInfo mi;
    memset(&mi, 0, sizeof(mi));
    mi.name = &mname;
    mi.call_func = call_fn;
    mi.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    mi.has_return_value = has_ret ? 1 : 0;
    mi.return_value_info = has_ret ? &ret_info : NULL;
    mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    mi.argument_count = argc;
    mi.arguments_info = argc > 0 ? arg_infos : NULL;
    mi.arguments_metadata = argc > 0 ? arg_meta : NULL;

    g_gd.classdb_register_method(g_gd.library, class_sn, &mi);

    gd_str_free(&empty_str);
    gd_sn_free(&empty_sn);
    gd_sn_free(&mname);
}

static void initialize_level(void *userdata, GDExtensionInitializationLevel level) {
    (void)userdata;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;

    GdOpaque class_sn, parent_sn;
    gd_sn_init(&class_sn, "AbyssalSteamBridge");
    gd_sn_init(&parent_sn, "RefCounted");

    if (g_gd.classdb_register_class6) {
        GDExtensionClassCreationInfo6 info;
        memset(&info, 0, sizeof(info));
        info.is_exposed = 1;
        info.create_instance_func = bridge_create;
        info.free_instance_func = bridge_free;
        g_gd.classdb_register_class6(g_gd.library, &class_sn, &parent_sn, &info);
    } else if (g_gd.classdb_register_class4) {
        GDExtensionClassCreationInfo4 info;
        memset(&info, 0, sizeof(info));
        info.is_exposed = 1;
        info.create_instance_func = bridge_create;
        info.free_instance_func = bridge_free;
        g_gd.classdb_register_class4(g_gd.library, &class_sn, &parent_sn, &info);
    }

    const GDExtensionVariantType T_INT[] = { GDEXTENSION_VARIANT_TYPE_INT };
    const GDExtensionVariantType T_STR[] = { GDEXTENSION_VARIANT_TYPE_STRING };
    const GDExtensionVariantType T_STR_INT[] = { GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_INT };
    const GDExtensionVariantType T_STR_STR[] = { GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_STRING };
    const GDExtensionVariantType T_STR_INT_INT[] = { GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT };
    const GDExtensionVariantType T_TIMELINE_EV[] = { GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_STRING, GDEXTENSION_VARIANT_TYPE_INT };

    register_method(&class_sn, "is_library_loaded", m_is_library_loaded, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "get_sdk_version", m_get_sdk_version, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);
    register_method(&class_sn, "restart_app_if_necessary", m_restart_app_if_necessary, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_INT);
    register_method(&class_sn, "init_steam", m_init_steam, true, GDEXTENSION_VARIANT_TYPE_STRING, 1, T_INT);
    register_method(&class_sn, "shutdown_steam", m_shutdown_steam, false, GDEXTENSION_VARIANT_TYPE_NIL, 0, NULL);
    register_method(&class_sn, "is_initialized", m_is_initialized, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "is_steam_running", m_is_steam_running, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "poll_callbacks", m_poll_callbacks, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);

    register_method(&class_sn, "get_app_id", m_get_app_id, true, GDEXTENSION_VARIANT_TYPE_INT, 0, NULL);
    register_method(&class_sn, "get_app_build_id", m_get_app_build_id, true, GDEXTENSION_VARIANT_TYPE_INT, 0, NULL);
    register_method(&class_sn, "get_steam_id", m_get_steam_id, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);
    register_method(&class_sn, "is_logged_on", m_is_logged_on, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "get_persona_name", m_get_persona_name, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);
    register_method(&class_sn, "get_current_game_language", m_get_current_game_language, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);
    register_method(&class_sn, "get_steam_ui_language", m_get_steam_ui_language, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);
    register_method(&class_sn, "is_dlc_installed", m_is_dlc_installed, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_INT);
    register_method(&class_sn, "is_subscribed_app", m_is_subscribed_app, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_INT);
    register_method(&class_sn, "is_overlay_enabled", m_is_overlay_enabled, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "is_big_picture", m_is_big_picture, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "is_steam_hardware", m_is_steam_hardware, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "set_overlay_notification_position", m_set_overlay_notification_position, false, GDEXTENSION_VARIANT_TYPE_NIL, 1, T_INT);

    register_method(&class_sn, "set_achievement", m_set_achievement, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_STR);
    register_method(&class_sn, "get_achievement", m_get_achievement, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_STR);
    register_method(&class_sn, "clear_achievement", m_clear_achievement, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_STR);
    register_method(&class_sn, "indicate_achievement_progress", m_indicate_achievement_progress, true, GDEXTENSION_VARIANT_TYPE_BOOL, 3, T_STR_INT_INT);
    register_method(&class_sn, "set_stat_int", m_set_stat_int, true, GDEXTENSION_VARIANT_TYPE_BOOL, 2, T_STR_INT);
    register_method(&class_sn, "get_stat_int", m_get_stat_int, true, GDEXTENSION_VARIANT_TYPE_INT, 1, T_STR);
    register_method(&class_sn, "store_stats", m_store_stats, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);

    register_method(&class_sn, "set_rich_presence", m_set_rich_presence, true, GDEXTENSION_VARIANT_TYPE_BOOL, 2, T_STR_STR);
    register_method(&class_sn, "clear_rich_presence", m_clear_rich_presence, false, GDEXTENSION_VARIANT_TYPE_NIL, 0, NULL);
    register_method(&class_sn, "activate_overlay", m_activate_overlay, false, GDEXTENSION_VARIANT_TYPE_NIL, 1, T_STR);
    register_method(&class_sn, "activate_overlay_store", m_activate_overlay_store, false, GDEXTENSION_VARIANT_TYPE_NIL, 1, T_INT);

    register_method(&class_sn, "is_cloud_enabled", m_is_cloud_enabled, true, GDEXTENSION_VARIANT_TYPE_BOOL, 0, NULL);
    register_method(&class_sn, "cloud_file_exists", m_cloud_file_exists, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_STR);
    register_method(&class_sn, "cloud_file_timestamp", m_cloud_file_timestamp, true, GDEXTENSION_VARIANT_TYPE_INT, 1, T_STR);
    register_method(&class_sn, "cloud_file_size", m_cloud_file_size, true, GDEXTENSION_VARIANT_TYPE_INT, 1, T_STR);
    register_method(&class_sn, "cloud_file_write_base64", m_cloud_file_write_base64, true, GDEXTENSION_VARIANT_TYPE_BOOL, 2, T_STR_STR);
    register_method(&class_sn, "cloud_file_read_base64", m_cloud_file_read_base64, true, GDEXTENSION_VARIANT_TYPE_STRING, 1, T_STR);
    register_method(&class_sn, "cloud_file_delete", m_cloud_file_delete, true, GDEXTENSION_VARIANT_TYPE_BOOL, 1, T_STR);
    register_method(&class_sn, "cloud_get_quota", m_cloud_get_quota, true, GDEXTENSION_VARIANT_TYPE_STRING, 0, NULL);

    register_method(&class_sn, "trigger_screenshot", m_trigger_screenshot, false, GDEXTENSION_VARIANT_TYPE_NIL, 0, NULL);
    register_method(&class_sn, "timeline_set_game_mode", m_timeline_set_game_mode, false, GDEXTENSION_VARIANT_TYPE_NIL, 1, T_INT);
    register_method(&class_sn, "timeline_set_tooltip", m_timeline_set_tooltip, false, GDEXTENSION_VARIANT_TYPE_NIL, 1, T_STR);
    register_method(&class_sn, "timeline_add_event", m_timeline_add_event, false, GDEXTENSION_VARIANT_TYPE_NIL, 4, T_TIMELINE_EV);

    gd_sn_free(&parent_sn);
    gd_sn_free(&class_sn);
}

static void deinitialize_level(void *userdata, GDExtensionInitializationLevel level) {
    (void)userdata;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    if (g_steam.initialized && g_steam.shutdown) {
        g_steam.shutdown();
    }
    g_steam.initialized = false;
    g_steam.manual_dispatch = false;
    steam_clear_interfaces();
    if (g_gd.classdb_unregister_class) {
        GdOpaque class_sn;
        gd_sn_init(&class_sn, "AbyssalSteamBridge");
        g_gd.classdb_unregister_class(g_gd.library, &class_sn);
        gd_sn_free(&class_sn);
    }
}

STEAM_EXPORT GDExtensionBool abyssal_steam_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization
) {
    memset(&g_gd, 0, sizeof(g_gd));
    memset(&g_steam, 0, sizeof(g_steam));
    g_gd.library = p_library;

    g_gd.string_new_utf8 = (GDExtensionInterfaceStringNewWithUtf8Chars)(void *)p_get_proc_address("string_new_with_utf8_chars");
    g_gd.string_to_utf8 = (GDExtensionInterfaceStringToUtf8Chars)(void *)p_get_proc_address("string_to_utf8_chars");
    g_gd.string_name_new_utf8 = (GDExtensionInterfaceStringNameNewWithUtf8Chars)(void *)p_get_proc_address("string_name_new_with_utf8_chars");
    g_gd.get_variant_from_type = (GDExtensionInterfaceGetVariantFromTypeConstructor)(void *)p_get_proc_address("get_variant_from_type_constructor");
    g_gd.get_variant_to_type = (GDExtensionInterfaceGetVariantToTypeConstructor)(void *)p_get_proc_address("get_variant_to_type_constructor");
    g_gd.variant_get_ptr_destructor = (GDExtensionInterfaceVariantGetPtrDestructor)(void *)p_get_proc_address("variant_get_ptr_destructor");
    g_gd.variant_new_nil = (GDExtensionInterfaceVariantNewNil)(void *)p_get_proc_address("variant_new_nil");
    g_gd.object_set_instance = (GDExtensionInterfaceObjectSetInstance)(void *)p_get_proc_address("object_set_instance");
    g_gd.classdb_construct_object3 = (GDExtensionInterfaceClassdbConstructObject3)(void *)p_get_proc_address("classdb_construct_object3");
    g_gd.classdb_construct_object2 = (GDExtensionInterfaceClassdbConstructObject2)(void *)p_get_proc_address("classdb_construct_object2");
    g_gd.classdb_register_class6 = (GDExtensionInterfaceClassdbRegisterExtensionClass6)(void *)p_get_proc_address("classdb_register_extension_class6");
    g_gd.classdb_register_class4 = (GDExtensionInterfaceClassdbRegisterExtensionClass4)(void *)p_get_proc_address("classdb_register_extension_class4");
    g_gd.classdb_register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)(void *)p_get_proc_address("classdb_register_extension_class_method");
    g_gd.classdb_unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)(void *)p_get_proc_address("classdb_unregister_extension_class");

    if (!g_gd.string_new_utf8 || !g_gd.string_to_utf8 || !g_gd.string_name_new_utf8 ||
        !g_gd.get_variant_from_type || !g_gd.get_variant_to_type || !g_gd.variant_get_ptr_destructor ||
        !g_gd.object_set_instance || !g_gd.classdb_register_method ||
        (!g_gd.classdb_register_class6 && !g_gd.classdb_register_class4)) {
        return 0;
    }

    g_gd.from_bool = g_gd.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    g_gd.from_int = g_gd.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    g_gd.from_string = g_gd.get_variant_from_type(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.to_bool = g_gd.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    g_gd.to_int = g_gd.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_INT);
    g_gd.to_string = g_gd.get_variant_to_type(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.destroy_string = g_gd.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
    g_gd.destroy_string_name = g_gd.variant_get_ptr_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->userdata = NULL;
    r_initialization->initialize = initialize_level;
    r_initialization->deinitialize = deinitialize_level;
    return 1;
}
