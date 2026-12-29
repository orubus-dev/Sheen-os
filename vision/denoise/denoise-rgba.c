#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include "sheen/denoise.h"
int sheen_denoise_rgba(sheen_vision_frame *f,uint8_t strength){
    if(!f)return 22;
    if(f->format!=SHEEN_PIXEL_RGBA8888&&f->format!=SHEEN_PIXEL_BGRA8888)return 95;
    if(sheen_vision_frame_validate(f))return 22;
    if(!strength)return 0;
    size_t bytes=(size_t)f->planes[0].stride*f->height;uint8_t *tmp=malloc(bytes);if(!tmp)return 12;
    memcpy(tmp,f->planes[0].data,bytes); /* preserve row padding */
    for(uint32_t y=0;y<f->height;y++)for(uint32_t x=0;x<f->width;x++){
        uint8_t *o=tmp+(size_t)y*f->planes[0].stride+(size_t)x*4;
        for(int k=0;k<3;k++){
            unsigned sum=0,count=0;
            for(int dy=-1;dy<=1;dy++){int yy=(int)y+dy;if(yy<0)yy=0;if(yy>=(int)f->height)yy=f->height-1;
                for(int dx=-1;dx<=1;dx++){int xx=(int)x+dx;if(xx<0)xx=0;if(xx>=(int)f->width)xx=f->width-1;
                    sum+=f->planes[0].data[(size_t)yy*f->planes[0].stride+(size_t)xx*4+k];count++;
                }}
            uint8_t filtered=(uint8_t)((sum+count/2)/count);
            uint8_t original=f->planes[0].data[(size_t)y*f->planes[0].stride+(size_t)x*4+k];
            o[k]=(uint8_t)(((unsigned)original*(255-strength)+(unsigned)filtered*strength+127)/255);
        }
        o[3]=f->planes[0].data[(size_t)y*f->planes[0].stride+(size_t)x*4+3];
    }
    memcpy(f->planes[0].data,tmp,bytes);free(tmp);return 0;
}
