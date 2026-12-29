#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "sheen/vision-frame.h"

struct sheen_vision_pipeline {
    sheen_vision_stage stages[SHEEN_VISION_MAX_STAGES];
    size_t count;
};

int sheen_vision_frame_validate(const sheen_vision_frame *f) {
    if (!f || !f->width || !f->height) return EINVAL;
    size_t planes;
    switch (f->format) {
        case SHEEN_PIXEL_RGBA8888:
        case SHEEN_PIXEL_BGRA8888: planes = 1; break;
        case SHEEN_PIXEL_NV12:
        case SHEEN_PIXEL_P010: planes = 2; break;
        case SHEEN_PIXEL_YUV420P: planes = 3; break;
        default: return EINVAL;
    }
    if (f->plane_count != planes) return EINVAL;
    for (size_t i = 0; i < planes; ++i) {
        const sheen_frame_plane *p = &f->planes[i];
        const uint32_t rows = i ? f->height / 2 + f->height % 2 : f->height;
        uint64_t row_bytes = f->width;
        if (i) {
            /* Chroma covers a 2x2 luma block, including odd frame edges. */
            row_bytes = f->width / 2 + f->width % 2;
            if (f->format != SHEEN_PIXEL_YUV420P) row_bytes *= 2;
        }
        if (f->format == SHEEN_PIXEL_P010) row_bytes *= 2;
        if (planes == 1) row_bytes *= 4;
        if (!p->data || p->stride < row_bytes || rows > p->size / p->stride)
            return EINVAL;
    }
    return 0;
}
sheen_vision_pipeline *sheen_vision_pipeline_create(void) {
    return calloc(1,sizeof(sheen_vision_pipeline));
}
int sheen_vision_pipeline_add(sheen_vision_pipeline *p,const sheen_vision_stage *s) {
    if(!p||!s||!s->id||!s->process||p->count>=SHEEN_VISION_MAX_STAGES) return EINVAL;
    p->stages[p->count++]=*s;
    return 0;
}
int sheen_vision_pipeline_process(sheen_vision_pipeline *p,sheen_vision_frame *f) {
    if(!p||!f) return EINVAL;
    int rc=sheen_vision_frame_validate(f);
    if(rc) return rc;
    for(size_t i=0;i<p->count;i++) {
        rc=p->stages[i].process(p->stages[i].ctx,f);
        if(rc) return rc;
        rc=sheen_vision_frame_validate(f);
        if(rc) return rc;
    }
    return 0;
}
void sheen_vision_pipeline_close(sheen_vision_pipeline *p) {
    if(!p)return;
    for(size_t i=0;i<p->count;i++) if(p->stages[i].close) p->stages[i].close(p->stages[i].ctx);
    free(p);
}

void sheen_vision_frame_release(sheen_vision_frame *f){if(!f)return;for(size_t i=0;i<f->plane_count;i++){free(f->planes[i].data);f->planes[i].data=NULL;}memset(f,0,sizeof(*f));}
