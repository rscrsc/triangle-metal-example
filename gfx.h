// gfx.h
#pragma once
#include <cstdint>

namespace gfx {

struct InitParams {
    void* nativeView = nullptr;
    uint32_t width = 0, height = 0;
};

bool init(const InitParams& p);
void resize(uint32_t w, uint32_t h);
void draw_frame();
void shutdown();

} // namespace gfx



