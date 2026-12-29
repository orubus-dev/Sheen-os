#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sheen/epg.h"
static void json_string(const char *text) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)text; *p; p++) {
        if (*p == '"' || *p == '\\') putchar('\\');
        if (*p < 32) printf("\\u%04x", (unsigned)*p);
        else putchar(*p);
    }
    putchar('"');
}
int main(int argc,char **argv){
    if(argc<2){fprintf(stderr,"usage: %s FILE [--dvb SERVICE_ID]\n",argv[0]);return 2;}
    static sheen_epg_document d; int rc;
    if(argc==4 && !strcmp(argv[2],"--dvb")){
        unsigned long sid=strtoul(argv[3],NULL,10);
        if(sid>65535){fprintf(stderr,"invalid service id\n");return 2;}
        rc=sheen_epg_parse_dvb_ts(argv[1],(uint16_t)sid,&d);
    }else rc=sheen_epg_parse_xmltv(argv[1],&d);
    if(rc){fprintf(stderr,"epg parse failed: %d\n",rc);return 1;}
    printf("{\"event_count\":%zu,\"events\":[", d.event_count);
    for (size_t i = 0; i < d.event_count; ++i) {
        const sheen_epg_event *e = &d.events[i];
        if (i) putchar(',');
        fputs("{\"channel_id\":", stdout);
        json_string(e->channel_id);
        printf(",\"service_id\":%u,\"event_id\":%u,\"start_ms\":%lld,\"end_ms\":%lld,"
               "\"running_status\":%u,\"free_ca_mode\":%u,\"title\":",
               e->service_id, e->event_id, (long long)e->start_ms, (long long)e->end_ms,
               e->running_status, e->free_ca_mode);
        json_string(e->title);
        fputs(",\"description\":", stdout);
        json_string(e->description);
        putchar('}');
    }
    puts("]}");
    return 0;
}
