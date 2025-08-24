#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <Cocoa/Cocoa.h>
#include "gfx.h"

namespace {
    static id<MTLDevice>               gDev  = nil;
    static id<MTLCommandQueue>         gQ    = nil;
    static id<MTLRenderPipelineState>  gPSO  = nil;
    static CAMetalLayer*               gLayer = nil;

    static const NSUInteger kMaxFramesInFlight = 3;
    static dispatch_semaphore_t        gInflightSem = nullptr;
    static NSUInteger                  gFrameIndex = 0;

    // Geometry
    static id<MTLBuffer>               gVB = nil;
    static NSUInteger                  gVBStride = 0;

    // Per-frame small uniform ring buffer (if you add dynamic data later)
    static id<MTLBuffer>               gPerFrameUB[kMaxFramesInFlight] = {nil, nil, nil};

    static NSString* kMSL = @R"(
    #include <metal_stdlib>
    using namespace metal;

    // Vertex: pos (float2), color packed as uchar4 (sRGB-ish)
    struct VSIn {
        float2 pos [[attribute(0)]];
        float4 col [[attribute(1)]];   // was: uchar4
    };

    struct VSOut {
        float4 position [[position]];
        half3  color;
    };

    vertex VSOut vmain(VSIn in [[stage_in]]) {
        VSOut o;
        o.position = float4(in.pos, 0.0, 1.0);
        o.color    = half3(in.col.rgb);  // already normalized, no divide needed
        return o;
    }

    fragment half4 fmain(VSOut in [[stage_in]])
    {
        // Simple passthrough, color already half precision.
        return half4(in.color, half(1.0));
    }
    )";

    static CAMetalLayer* ConfigureLayer(NSView* view, id<MTLDevice> dev, uint32_t w, uint32_t h) {
        view.wantsLayer = YES;
        CAMetalLayer* layer = (CAMetalLayer*)view.layer;
        if (![layer isKindOfClass:[CAMetalLayer class]]) {
            layer = [CAMetalLayer layer];
            view.layer = layer;
        }
        layer.device = dev;

        layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
        layer.colorspace = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);

        layer.framebufferOnly = YES;           // enable tile-based fast paths
        layer.drawableSize = CGSizeMake(w, h);
        layer.opaque = YES;
        layer.allowsNextDrawableTimeout = NO;  // don't block if the system is momentarily starved

        // Triple-buffer the swapchain when available (reduces CPU/GPU sync)
        if ([layer respondsToSelector:@selector(setMaximumDrawableCount:)]) {
            layer.maximumDrawableCount = 3;
        }
        return layer;
    }

    static id<MTLRenderPipelineState> BuildPipeline(id<MTLDevice> dev, CAMetalLayer* layer) {
        NSError* err = nil;
        id<MTLLibrary> lib = [dev newDefaultLibrary]; // preferred (offline .metallib packed in app)
        if (!lib) {
            MTLCompileOptions* opts = [MTLCompileOptions new];
            lib = [dev newLibraryWithSource:kMSL options:opts error:&err];
            if (!lib) {
                NSLog(@"Metal library compile error: %@", err);
                return nil;
            }
        }

        id<MTLFunction> vfn = [lib newFunctionWithName:@"vmain"];
        id<MTLFunction> ffn = [lib newFunctionWithName:@"fmain"];

        MTLVertexDescriptor* vd = [MTLVertexDescriptor vertexDescriptor];
        vd.attributes[0].format = MTLVertexFormatFloat2;
        vd.attributes[0].offset = 0;
        vd.attributes[0].bufferIndex = 0;

        vd.attributes[1].format = MTLVertexFormatUChar4Normalized;
        vd.attributes[1].offset = 8;
        vd.attributes[1].bufferIndex = 0;

        vd.layouts[0].stride = 12;
        vd.layouts[0].stepFunction = MTLVertexStepFunctionPerVertex;

        MTLRenderPipelineDescriptor* pso = [MTLRenderPipelineDescriptor new];
        pso.label = @"TrianglePipeline";
        pso.vertexFunction = vfn;
        pso.fragmentFunction = ffn;
        pso.vertexDescriptor = vd;
        pso.colorAttachments[0].pixelFormat = layer.pixelFormat;

        id<MTLRenderPipelineState> p = [dev newRenderPipelineStateWithDescriptor:pso error:&err];
        if (!p) {
            NSLog(@"Failed to create pipeline: %@", err);
        }
        return p;
    }

    static id<MTLBuffer> CreateStaticVB(id<MTLDevice> dev, id<MTLCommandQueue> q, const void* data, size_t size) {
        id<MTLBuffer> gpu = [dev newBufferWithLength:size
                                              options:MTLResourceStorageModePrivate];
        // Write-combined (write fast, read slow, upload only) staging buffer for one-time upload.
        id<MTLBuffer> staging = [dev newBufferWithBytes:data
                                                 length:size
                                                options:(MTLResourceStorageModeShared | MTLResourceCPUCacheModeWriteCombined)];

        id<MTLCommandBuffer> cb = [q commandBuffer];
        cb.label = @"UploadVB";
        id<MTLBlitCommandEncoder> blit = [cb blitCommandEncoder];
        [blit copyFromBuffer:staging sourceOffset:0 toBuffer:gpu destinationOffset:0 size:size];
        [blit endEncoding];
        [cb commit];
        [cb waitUntilCompleted]; // one-time sync at init
        return gpu;
    }

    // Make small per-frame uniform buffers (write-combined; helpful if you add dynamic data). (Not used yet)
    static void CreatePerFrameUB(id<MTLDevice> dev, NSUInteger bytes) {
        for (NSUInteger i = 0; i < kMaxFramesInFlight; ++i) {
            gPerFrameUB[i] = [dev newBufferWithLength:bytes
                                              options:(MTLResourceStorageModeShared | MTLResourceCPUCacheModeWriteCombined)];
            gPerFrameUB[i].label = [NSString stringWithFormat:@"UB%lu", (unsigned long)i];
        }
    }
}

namespace gfx {

bool init(const InitParams& p) {
        @autoreleasepool {
        gDev = MTLCreateSystemDefaultDevice();
        if (!gDev) {
            NSLog(@"No Metal device.");
            return false;
        }
        gQ = [gDev newCommandQueue];
        if (!gQ) {
            NSLog(@"Failed to create command queue.");
            return false;
        }

        NSView* view = (__bridge NSView*)p.nativeView;
        if (!view) {
            NSLog(@"gfx_init: null NSView*");
            return false;
        }

        gLayer = ConfigureLayer(view, gDev, p.width, p.height);
        if (!gLayer) return false;

        gPSO = BuildPipeline(gDev, gLayer);
        if (!gPSO) return false;

        struct Vertex { float x, y; uint8_t r, g, b, a; };
        const Vertex tri[3] = {
            { -0.6f, -0.6f, 255,  64,  64, 255 },
            {  0.0f,  0.7f,  64, 255,  64, 255 },
            {  0.6f, -0.6f,  64,  64, 255, 255 }
        };
        gVBStride = sizeof(Vertex);
        gVB = CreateStaticVB(gDev, gQ, tri, sizeof(tri));
        if (!gVB) return false;
        gVB.label = @"TriangleVB";

        CreatePerFrameUB(gDev, 256); // 256B — aligns well; currently unused but ready.

        gInflightSem = dispatch_semaphore_create(kMaxFramesInFlight);
        gFrameIndex = 0;

        return true;
    }
}

void resize(uint32_t w, uint32_t h) {
    @autoreleasepool {
        if (!gLayer) return;
        gLayer.drawableSize = CGSizeMake(w, h);
    }
}

void draw_frame() {
    @autoreleasepool {
        if (!gLayer || !gPSO) return;

        dispatch_semaphore_wait(gInflightSem, DISPATCH_TIME_FOREVER);
        const NSUInteger fi = gFrameIndex % kMaxFramesInFlight;

        id<CAMetalDrawable> drawable = [gLayer nextDrawable];
        if (!drawable) {
            dispatch_semaphore_signal(gInflightSem);
            return;
        }

        MTLRenderPassDescriptor* rp = [MTLRenderPassDescriptor renderPassDescriptor];
        rp.colorAttachments[0].texture = drawable.texture;
        rp.colorAttachments[0].loadAction  = MTLLoadActionClear;
        rp.colorAttachments[0].storeAction = MTLStoreActionStore;
        rp.colorAttachments[0].clearColor  = MTLClearColorMake(0.08, 0.10, 0.12, 1.0);

        id<MTLCommandBuffer> cb = [gQ commandBuffer];
        cb.label = @"Frame";

        __block dispatch_semaphore_t sem = gInflightSem;
        [cb addCompletedHandler:^(__unused id<MTLCommandBuffer>){
            dispatch_semaphore_signal(sem);
        }];

        id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
        [enc setRenderPipelineState:gPSO];
        [enc setCullMode:MTLCullModeNone];
        [enc setFrontFacingWinding:MTLWindingCounterClockwise];

        [enc setVertexBuffer:gVB offset:0 atIndex:0];
        [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [enc endEncoding];
        [cb presentDrawable:drawable];
        [cb commit];

        gFrameIndex = (fi + 1);
    }
}

void shutdown() {
    @autoreleasepool {
        for (NSUInteger i = 0; i < kMaxFramesInFlight; ++i) gPerFrameUB[i] = nil;
        gVB = nil;
        gPSO = nil;
        gLayer = nil;
        gQ = nil;
        gDev = nil;
        gInflightSem = nullptr;
        gFrameIndex = 0;
    }
}

} // namespace gfx

