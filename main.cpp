#define RGFW_IMPLEMENTATION
#include "RGFW.h"

#include <cstdio>
#include <stdexcept>
#include <string>
#include "gfx.h"

struct VideoCtx {
    const int W = 800, H = 600;
    const std::string title = "Trinagle (Metal) Example";

    RGFW_window* window = nullptr;
    void* nativeView = nullptr;
    VideoCtx() {
        window = RGFW_createWindow(title.c_str(),
                                0, 0, W, H,
                                RGFW_windowCenter | RGFW_windowNoResize);
        if (!window) {
            throw std::runtime_error("RGFW_createWindow failed");
        }

        #ifdef __APPLE__
        #if TARGET_OS_OSX
        nativeView = (void*)RGFW_window_getView_OSX(window);
        if (!nativeView) {
            RGFW_window_close(window);
            throw std::runtime_error("Failed to acquire NSView* from RGFW.");
        }
        #endif
        #endif

        gfx::InitParams p;
        p.nativeView = nativeView;
        p.width = W; p.height = H;
        if (!gfx::init(p)) {
            RGFW_window_close(window);
            throw std::runtime_error("gfx::init failed");
        }
    }
    ~VideoCtx() {
        gfx::shutdown();
        if (window) RGFW_window_close(window);
    }
};

int main() {
try {
    VideoCtx vc;

    RGFW_setKeyCallback([](RGFW_window* w, RGFW_key key, uint8_t keyChar,
                           RGFW_keymod keyMod, RGFW_bool repeat, RGFW_bool pressed) {
        (void)keyChar; (void)keyMod; (void)repeat;
        if (pressed && key == RGFW_escape) {
            RGFW_window_setShouldClose(w, 1);
        }
    });

    while (RGFW_window_shouldClose(vc.window) == RGFW_FALSE) {
        RGFW_event ev;
        while (RGFW_window_checkEvent(vc.window, &ev)) {
            if (ev.type == RGFW_quit) RGFW_window_setShouldClose(vc.window, 1);
        }
        gfx::draw_frame();
    }
} catch (const std::exception& e) {
    std::fprintf(stderr, "ERROR: %s\n", e.what());
    return 1;
}
    return 0;
}

