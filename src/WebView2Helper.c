/*
 * WebView2Helper.c - Native COM callback helper for AutoIt WebView2 UDF
 * Author: Ralle1976
 *
 * This DLL provides proper COM callback implementations for WebView2
 * and communicates back to AutoIt via Windows messages.
 *
 * Compile with: cl /LD /MD WebView2Helper.c /Fe:WebView2Helper.dll ole32.lib
 */

#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#include <windows.h>
#include <objbase.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>

/* WebView2 interface GUIDs */
static const GUID IID_ICoreWebView2Environment =
    {0xb96d755e, 0x0319, 0x4e92, {0xa2, 0x96, 0x23, 0x43, 0x6f, 0x46, 0xa1, 0xfc}};

static const GUID IID_ICoreWebView2Controller =
    {0x4d00c0d1, 0x9434, 0x4eb6, {0x80, 0x78, 0x86, 0x97, 0xa5, 0x60, 0x33, 0x4f}};

static const GUID IID_ICoreWebView2 =
    {0x76eceacb, 0x0462, 0x4d94, {0xac, 0x83, 0x42, 0x3a, 0x67, 0x93, 0x77, 0x5e}};

/* Window message IDs for AutoIt communication
 * These have to be the ones Include/WebView2_Callbacks.au3 declares
 * ($WM_WV2_*). WM_APP, not WM_USER: the UDF reads WM_APP. A helper that
 * posts on WM_USER is not read - the waits time out, and a creation the
 * runtime refused looks like one that never answered.
 *
 * The two messages of a creation only wake the waiting call. Any process
 * can post them, so the UDF takes neither the pointer nor the result code
 * from them: it asks WV2Helper_GetHandlerResult for what the runtime handed
 * the handler of that creation. */
#define WM_WV2_ENVIRONMENT_CREATED  (WM_APP + 100)
#define WM_WV2_CONTROLLER_CREATED   (WM_APP + 101)
#define WM_WV2_NAVIGATION_COMPLETED (WM_APP + 102)
#define WM_WV2_WEB_MESSAGE_RECEIVED (WM_APP + 103)
#define WM_WV2_SCRIPT_COMPLETED     (WM_APP + 104)

/* Global state */
static HWND g_hNotifyWnd = NULL;
static void* g_pEnvironment = NULL;
static void* g_pController = NULL;
static void* g_pWebView2 = NULL;
static CRITICAL_SECTION g_cs;
static BOOL g_bCriticalSectionReady = FALSE;
static BOOL g_bInitialized = FALSE;

/* Every handler locks g_cs. One can be had, and called, without
 * WV2Helper_Initialize and after WV2Helper_Cleanup, so the lock is made by
 * whoever needs it first and stays for the process. The UDF calls from one
 * thread; a first call from two threads at once is not guarded. */
static void EnsureCriticalSection(void) {
    if (!g_bCriticalSectionReady) {
        InitializeCriticalSection(&g_cs);
        g_bCriticalSectionReady = TRUE;
    }
}

/* Forward declarations */
typedef struct NavigationHandler NavigationHandler;
typedef struct WebMessageHandler WebMessageHandler;
typedef struct ScriptHandler ScriptHandler;

/* What a completed handler of a creation keeps. Invoke writes the answer of
 * the runtime under g_cs; the waiting call reads it through
 * WV2Helper_GetHandlerResult. The answer stays with the handler it was given
 * to: the globals below keep the last object of any creation, which a late
 * answer of an earlier one can change. A handler of the environment and a
 * handler of the controller are the same thing with another vtable. */
typedef struct CreationHandler {
    void** lpVtbl;
    LONG refCount;
    HWND hNotifyWnd;
    BOOL done;
    HRESULT result;
    void* object;   /* the environment or the controller the runtime handed over */
    void* webView;  /* the CoreWebView2 of that controller */
} CreationHandler;

typedef CreationHandler EnvironmentHandler;
typedef CreationHandler ControllerHandler;

/* ============================================================================
 * ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler Implementation
 * ============================================================================ */

typedef HRESULT (__stdcall *PFNENVINVOKE)(void* pHandler, HRESULT result, void* pEnv);

static HRESULT __stdcall EnvHandler_QueryInterface(EnvironmentHandler* pThis, REFIID riid, void** ppvObject) {
    if (IsEqualGUID(riid, &IID_IUnknown)) {
        *ppvObject = pThis;
        InterlockedIncrement(&pThis->refCount);
        return S_OK;
    }
    *ppvObject = NULL;
    return E_NOINTERFACE;
}

static ULONG __stdcall EnvHandler_AddRef(EnvironmentHandler* pThis) {
    return InterlockedIncrement(&pThis->refCount);
}

static ULONG __stdcall EnvHandler_Release(EnvironmentHandler* pThis) {
    LONG ref = InterlockedDecrement(&pThis->refCount);
    if (ref == 0) {
        /* vtable is a static array - must NOT be freed */
        free(pThis);
    }
    return ref;
}

static HRESULT __stdcall EnvHandler_Invoke(EnvironmentHandler* pThis, HRESULT result, void* pEnvironment) {
    EnterCriticalSection(&g_cs);

    if (SUCCEEDED(result) && pEnvironment != NULL) {
        g_pEnvironment = pEnvironment;
        pThis->object = pEnvironment;
        /* AddRef to keep the environment alive */
        ((ULONG (__stdcall *)(void*))(*((void***)pEnvironment))[1])(pEnvironment);
    }

    /* The answer stays with this handler: the wait of a later creation asks
     * for its own handler and does not find this one */
    pThis->result = result;
    pThis->done = TRUE;

    LeaveCriticalSection(&g_cs);

    /* Wake the waiting call. The UDF reads nothing out of the message. */
    if (pThis->hNotifyWnd) {
        PostMessage(pThis->hNotifyWnd, WM_WV2_ENVIRONMENT_CREATED, (WPARAM)result, (LPARAM)pEnvironment);
    }

    return S_OK;
}

/* VTable for EnvironmentHandler */
static void* EnvHandler_VTable[] = {
    EnvHandler_QueryInterface,
    EnvHandler_AddRef,
    EnvHandler_Release,
    EnvHandler_Invoke
};

/* ============================================================================
 * ICoreWebView2CreateCoreWebView2ControllerCompletedHandler Implementation
 * ============================================================================ */

static HRESULT __stdcall CtrlHandler_QueryInterface(ControllerHandler* pThis, REFIID riid, void** ppvObject) {
    if (IsEqualGUID(riid, &IID_IUnknown)) {
        *ppvObject = pThis;
        InterlockedIncrement(&pThis->refCount);
        return S_OK;
    }
    *ppvObject = NULL;
    return E_NOINTERFACE;
}

static ULONG __stdcall CtrlHandler_AddRef(ControllerHandler* pThis) {
    return InterlockedIncrement(&pThis->refCount);
}

static ULONG __stdcall CtrlHandler_Release(ControllerHandler* pThis) {
    LONG ref = InterlockedDecrement(&pThis->refCount);
    if (ref == 0) {
        /* vtable is a static array - must NOT be freed */
        free(pThis);
    }
    return ref;
}

static HRESULT __stdcall CtrlHandler_Invoke(ControllerHandler* pThis, HRESULT result, void* pController) {
    EnterCriticalSection(&g_cs);

    if (SUCCEEDED(result) && pController != NULL) {
        g_pController = pController;
        pThis->object = pController;
        /* AddRef to keep the controller alive */
        ((ULONG (__stdcall *)(void*))(*((void***)pController))[1])(pController);

        /* Get ICoreWebView2 from controller */
        /* get_CoreWebView2 is at VTable index 25 */
        void*** pCtrlVT = (void***)pController;
        void* pWebView2 = NULL;
        HRESULT hr = ((HRESULT (__stdcall *)(void*, void**))(*pCtrlVT)[25])(pController, &pWebView2);
        if (SUCCEEDED(hr) && pWebView2 != NULL) {
            /* AddRef the WebView2 */
            ((ULONG (__stdcall *)(void*))(*((void***)pWebView2))[1])(pWebView2);
            g_pWebView2 = pWebView2;
            pThis->webView = pWebView2;
        }
    }

    /* The answer stays with this handler, like the one of the environment */
    pThis->result = result;
    pThis->done = TRUE;

    LeaveCriticalSection(&g_cs);

    /* Wake the waiting call. The UDF reads nothing out of the message. */
    if (pThis->hNotifyWnd) {
        PostMessage(pThis->hNotifyWnd, WM_WV2_CONTROLLER_CREATED, (WPARAM)result, (LPARAM)pController);
    }

    return S_OK;
}

/* VTable for ControllerHandler */
static void* CtrlHandler_VTable[] = {
    CtrlHandler_QueryInterface,
    CtrlHandler_AddRef,
    CtrlHandler_Release,
    CtrlHandler_Invoke
};

/* ============================================================================
 * ICoreWebView2NavigationCompletedEventHandler Implementation
 * ============================================================================ */

typedef struct NavigationHandler {
    void** lpVtbl;
    LONG refCount;
    HWND hNotifyWnd;
} NavigationHandler;

static HRESULT __stdcall NavHandler_QueryInterface(NavigationHandler* pThis, REFIID riid, void** ppvObject) {
    if (IsEqualGUID(riid, &IID_IUnknown)) {
        *ppvObject = pThis;
        InterlockedIncrement(&pThis->refCount);
        return S_OK;
    }
    *ppvObject = NULL;
    return E_NOINTERFACE;
}

static ULONG __stdcall NavHandler_AddRef(NavigationHandler* pThis) {
    return InterlockedIncrement(&pThis->refCount);
}

static ULONG __stdcall NavHandler_Release(NavigationHandler* pThis) {
    LONG ref = InterlockedDecrement(&pThis->refCount);
    if (ref == 0) {
        /* vtable is a static array - must NOT be freed */
        free(pThis);
    }
    return ref;
}

static HRESULT __stdcall NavHandler_Invoke(NavigationHandler* pThis, void* pSender, void* pArgs) {
    BOOL isSuccess = FALSE;

    if (pArgs != NULL) {
        /* get_IsSuccess is at VTable index 3 */
        void*** pArgsVT = (void***)pArgs;
        ((HRESULT (__stdcall *)(void*, BOOL*))(*pArgsVT)[3])(pArgs, &isSuccess);
    }

    /* Notify AutoIt */
    if (pThis->hNotifyWnd) {
        PostMessage(pThis->hNotifyWnd, WM_WV2_NAVIGATION_COMPLETED, (WPARAM)isSuccess, 0);
    }

    return S_OK;
}

/* VTable for NavigationHandler */
static void* NavHandler_VTable[] = {
    NavHandler_QueryInterface,
    NavHandler_AddRef,
    NavHandler_Release,
    NavHandler_Invoke
};

/* ============================================================================
 * ICoreWebView2WebMessageReceivedEventHandler Implementation
 * ============================================================================ */

/* Shared message buffer for AutoIt */
static WCHAR g_szLastMessage[32768] = {0};

typedef struct WebMessageHandler {
    void** lpVtbl;
    LONG refCount;
    HWND hNotifyWnd;
} WebMessageHandler;

static HRESULT __stdcall MsgHandler_QueryInterface(WebMessageHandler* pThis, REFIID riid, void** ppvObject) {
    if (IsEqualGUID(riid, &IID_IUnknown)) {
        *ppvObject = pThis;
        InterlockedIncrement(&pThis->refCount);
        return S_OK;
    }
    *ppvObject = NULL;
    return E_NOINTERFACE;
}

static ULONG __stdcall MsgHandler_AddRef(WebMessageHandler* pThis) {
    return InterlockedIncrement(&pThis->refCount);
}

static ULONG __stdcall MsgHandler_Release(WebMessageHandler* pThis) {
    LONG ref = InterlockedDecrement(&pThis->refCount);
    if (ref == 0) {
        /* vtable is a static array - must NOT be freed */
        free(pThis);
    }
    return ref;
}

static HRESULT __stdcall MsgHandler_Invoke(WebMessageHandler* pThis, void* pSender, void* pArgs) {
    if (pArgs != NULL) {
        void*** pArgsVT = (void***)pArgs;
        LPWSTR pMessage = NULL;
        /* Prefer the plain string so postMessage("text") is not delivered JSON-quoted */
        /* TryGetWebMessageAsString is at VTable index 5 */
        HRESULT hr = ((HRESULT (__stdcall *)(void*, LPWSTR*))(*pArgsVT)[5])(pArgs, &pMessage);

        if (SUCCEEDED(hr) && pMessage != NULL) {
            EnterCriticalSection(&g_cs);
            wcsncpy_s(g_szLastMessage, 32768, pMessage, _TRUNCATE);
            LeaveCriticalSection(&g_cs);
            CoTaskMemFree(pMessage);
        } else {
            /* Not a string payload: deliver it as JSON instead */
            /* get_WebMessageAsJson is at VTable index 4 */
            hr = ((HRESULT (__stdcall *)(void*, LPWSTR*))(*pArgsVT)[4])(pArgs, &pMessage);
            if (SUCCEEDED(hr) && pMessage != NULL) {
                EnterCriticalSection(&g_cs);
                wcsncpy_s(g_szLastMessage, 32768, pMessage, _TRUNCATE);
                LeaveCriticalSection(&g_cs);
                CoTaskMemFree(pMessage);
            }
        }
    }

    /* Notify AutoIt */
    if (pThis->hNotifyWnd) {
        PostMessage(pThis->hNotifyWnd, WM_WV2_WEB_MESSAGE_RECEIVED, 0, 0);
    }

    return S_OK;
}

/* VTable for WebMessageHandler */
static void* MsgHandler_VTable[] = {
    MsgHandler_QueryInterface,
    MsgHandler_AddRef,
    MsgHandler_Release,
    MsgHandler_Invoke
};

/* ============================================================================
 * ICoreWebView2ExecuteScriptCompletedHandler Implementation
 * ============================================================================ */

static WCHAR g_szScriptResult[65536] = {0};

typedef struct ScriptHandler {
    void** lpVtbl;
    LONG refCount;
    HWND hNotifyWnd;
} ScriptHandler;

static HRESULT __stdcall ScriptHandler_QueryInterface(ScriptHandler* pThis, REFIID riid, void** ppvObject) {
    if (IsEqualGUID(riid, &IID_IUnknown)) {
        *ppvObject = pThis;
        InterlockedIncrement(&pThis->refCount);
        return S_OK;
    }
    *ppvObject = NULL;
    return E_NOINTERFACE;
}

static ULONG __stdcall ScriptHandler_AddRef(ScriptHandler* pThis) {
    return InterlockedIncrement(&pThis->refCount);
}

static ULONG __stdcall ScriptHandler_Release(ScriptHandler* pThis) {
    LONG ref = InterlockedDecrement(&pThis->refCount);
    if (ref == 0) {
        /* vtable is a static array - must NOT be freed */
        free(pThis);
    }
    return ref;
}

static HRESULT __stdcall ScriptHandler_Invoke(ScriptHandler* pThis, HRESULT errorCode, LPCWSTR resultObjectAsJson) {
    EnterCriticalSection(&g_cs);

    if (SUCCEEDED(errorCode) && resultObjectAsJson != NULL) {
        wcsncpy_s(g_szScriptResult, 65536, resultObjectAsJson, _TRUNCATE);
    } else {
        g_szScriptResult[0] = L'\0';
    }

    LeaveCriticalSection(&g_cs);

    /* Notify AutoIt */
    if (pThis->hNotifyWnd) {
        PostMessage(pThis->hNotifyWnd, WM_WV2_SCRIPT_COMPLETED, (WPARAM)errorCode, 0);
    }

    return S_OK;
}

/* VTable for ScriptHandler */
static void* ScriptHandler_VTable[] = {
    ScriptHandler_QueryInterface,
    ScriptHandler_AddRef,
    ScriptHandler_Release,
    ScriptHandler_Invoke
};

/* ============================================================================
 * Exported Functions
 * ============================================================================ */

__declspec(dllexport) BOOL __stdcall WV2Helper_Initialize(HWND hNotifyWnd) {
    if (!g_bInitialized) {
        EnsureCriticalSection();
        g_bInitialized = TRUE;
    }
    g_hNotifyWnd = hNotifyWnd;
    g_pEnvironment = NULL;
    g_pController = NULL;
    g_pWebView2 = NULL;
    return TRUE;
}

__declspec(dllexport) void __stdcall WV2Helper_Cleanup(void) {
    if (g_bInitialized) {
        EnterCriticalSection(&g_cs);

        if (g_pWebView2 != NULL) {
            ((ULONG (__stdcall *)(void*))(*((void***)g_pWebView2))[2])(g_pWebView2);
            g_pWebView2 = NULL;
        }
        if (g_pController != NULL) {
            ((ULONG (__stdcall *)(void*))(*((void***)g_pController))[2])(g_pController);
            g_pController = NULL;
        }
        if (g_pEnvironment != NULL) {
            ((ULONG (__stdcall *)(void*))(*((void***)g_pEnvironment))[2])(g_pEnvironment);
            g_pEnvironment = NULL;
        }

        LeaveCriticalSection(&g_cs);
        g_bInitialized = FALSE;
    }
}

/* The reference from the creation is kept and never released: the handler,
 * and with it the answer for the waiting call, stays readable for the life of
 * the process, also after the runtime let go of it. */
__declspec(dllexport) void* __stdcall WV2Helper_CreateEnvironmentHandler(HWND hNotifyWnd) {
    EnsureCriticalSection();
    EnvironmentHandler* pHandler = (EnvironmentHandler*)malloc(sizeof(EnvironmentHandler));
    if (pHandler == NULL) return NULL;

    pHandler->lpVtbl = EnvHandler_VTable;
    pHandler->refCount = 1;
    pHandler->hNotifyWnd = hNotifyWnd ? hNotifyWnd : g_hNotifyWnd;
    pHandler->done = FALSE;
    pHandler->result = S_OK;
    pHandler->object = NULL;
    pHandler->webView = NULL;

    return pHandler;
}

__declspec(dllexport) void* __stdcall WV2Helper_CreateControllerHandler(HWND hNotifyWnd) {
    EnsureCriticalSection();
    ControllerHandler* pHandler = (ControllerHandler*)malloc(sizeof(ControllerHandler));
    if (pHandler == NULL) return NULL;

    pHandler->lpVtbl = CtrlHandler_VTable;
    pHandler->refCount = 1;
    pHandler->hNotifyWnd = hNotifyWnd ? hNotifyWnd : g_hNotifyWnd;
    pHandler->done = FALSE;
    pHandler->result = S_OK;
    pHandler->object = NULL;
    pHandler->webView = NULL;

    return pHandler;
}

__declspec(dllexport) void* __stdcall WV2Helper_CreateNavigationHandler(HWND hNotifyWnd) {
    EnsureCriticalSection();
    NavigationHandler* pHandler = (NavigationHandler*)malloc(sizeof(NavigationHandler));
    if (pHandler == NULL) return NULL;

    pHandler->lpVtbl = NavHandler_VTable;
    pHandler->refCount = 1;
    pHandler->hNotifyWnd = hNotifyWnd ? hNotifyWnd : g_hNotifyWnd;

    return pHandler;
}

__declspec(dllexport) void* __stdcall WV2Helper_CreateWebMessageHandler(HWND hNotifyWnd) {
    EnsureCriticalSection();
    WebMessageHandler* pHandler = (WebMessageHandler*)malloc(sizeof(WebMessageHandler));
    if (pHandler == NULL) return NULL;

    pHandler->lpVtbl = MsgHandler_VTable;
    pHandler->refCount = 1;
    pHandler->hNotifyWnd = hNotifyWnd ? hNotifyWnd : g_hNotifyWnd;

    return pHandler;
}

__declspec(dllexport) void* __stdcall WV2Helper_CreateScriptHandler(HWND hNotifyWnd) {
    EnsureCriticalSection();
    ScriptHandler* pHandler = (ScriptHandler*)malloc(sizeof(ScriptHandler));
    if (pHandler == NULL) return NULL;

    pHandler->lpVtbl = ScriptHandler_VTable;
    pHandler->refCount = 1;
    pHandler->hNotifyWnd = hNotifyWnd ? hNotifyWnd : g_hNotifyWnd;

    return pHandler;
}

__declspec(dllexport) void* __stdcall WV2Helper_GetEnvironment(void) {
    return g_pEnvironment;
}

__declspec(dllexport) void* __stdcall WV2Helper_GetController(void) {
    return g_pController;
}

/* Whether the runtime called a completed handler of a creation, and what it
 * handed it: the result code, the environment or the controller, and for a
 * controller also its CoreWebView2. The waiting call asks for the handler it
 * had this DLL make, so a late answer of an earlier creation is not taken for
 * its own, whatever order the answers arrive in.
 * FALSE for anything that is no creation handler of this DLL: the pointer
 * comes from the UDF as a number, and it is not read where it points to
 * unless the memory there may be read. */
__declspec(dllexport) BOOL __stdcall WV2Helper_GetHandlerResult(void* pHandler, HRESULT* pResult, void** ppObject, void** ppWebView) {
    if (pHandler == NULL || pResult == NULL) return FALSE;

    MEMORY_BASIC_INFORMATION mbi;
    if (VirtualQuery(pHandler, &mbi, sizeof(mbi)) != sizeof(mbi)) return FALSE;
    /* PAGE_GUARD and PAGE_NOACCESS say no; otherwise one of the read flags
     * has to be set (PAGE_EXECUTE lets a page be executed, not read) */
    if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) != 0 || (mbi.Protect & 0xEE) == 0) return FALSE;
    if ((BYTE*)pHandler + sizeof(CreationHandler) > (BYTE*)mbi.BaseAddress + mbi.RegionSize) return FALSE;

    CreationHandler* p = (CreationHandler*)pHandler;
    if (p->lpVtbl != EnvHandler_VTable && p->lpVtbl != CtrlHandler_VTable) return FALSE;

    EnterCriticalSection(&g_cs);
    BOOL done = p->done;
    if (done) {
        *pResult = p->result;
        if (ppObject) *ppObject = p->object;
        if (ppWebView) *ppWebView = p->webView;
    }
    LeaveCriticalSection(&g_cs);
    return done;
}

__declspec(dllexport) void* __stdcall WV2Helper_GetWebView2(void) {
    return g_pWebView2;
}

__declspec(dllexport) LPCWSTR __stdcall WV2Helper_GetLastMessage(void) {
    return g_szLastMessage;
}

__declspec(dllexport) LPCWSTR __stdcall WV2Helper_GetScriptResult(void) {
    return g_szScriptResult;
}

/* DLL Entry Point */
BOOL WINAPI DllMain(HINSTANCE hinstDLL, DWORD fdwReason, LPVOID lpvReserved) {
    switch (fdwReason) {
        case DLL_PROCESS_ATTACH:
            DisableThreadLibraryCalls(hinstDLL);
            break;
        case DLL_PROCESS_DETACH:
            if (g_bInitialized) {
                WV2Helper_Cleanup();
            }
            break;
    }
    return TRUE;
}
