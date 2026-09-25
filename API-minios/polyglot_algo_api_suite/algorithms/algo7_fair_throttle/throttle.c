// Copyright (c) 2026 Devin B. Royal. All rights reserved. Unauthorized copying, modification, distribution, or use of this file, via any medium, is strictly prohibited. Proprietary and confidential.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_TENANTS 1024
typedef struct { char id[64]; double tokens; time_t last; } Tenant;

Tenant tenants[MAX_TENANTS];
int tenant_count = 0;
double rate_per_sec = 10.0;
double burst = 20.0;

int find_tenant(const char* id) {
    for(int i=0;i<tenant_count;i++) if(strcmp(tenants[i].id,id)==0) return i;
    return -1;
}

int allow(const char* id) {
    time_t now = time(NULL);
    int idx = find_tenant(id);
    if(idx<0) { idx=tenant_count++; strncpy(tenants[idx].id,id,63); tenants[idx].tokens=burst; tenants[idx].last=now; }
    double delta = difftime(now, tenants[idx].last);
    tenants[idx].tokens += delta * rate_per_sec;
    if(tenants[idx].tokens > burst) tenants[idx].tokens = burst;
    tenants[idx].last = now;
    if(tenants[idx].tokens >= 1.0) { tenants[idx].tokens -= 1.0; return 1; }
    return 0;
}

int main(int argc, char** argv) {
    if(argc<2) { printf("{\"error\":\"tenant_id required\"}\n"); return 1; }
    printf("{\"allowed\":%s}\n", allow(argv[1])? "true" : "false");
    return 0;
}
// End of file. © 2026 Devin B. Royal. All rights reserved.
