// Probe CPU time used outside the calling thread during isolated Accelerate DGEMM.
#define ACCELERATE_NEW_LAPACK
#define ACCELERATE_LAPACK_ILP64
#include <Accelerate/Accelerate.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double seconds(clockid_t id) {
    struct timespec time;
    if (clock_gettime(id, &time)) { perror("clock_gettime"); exit(1); }
    return time.tv_sec + 1e-9 * time.tv_nsec;
}

static void product(int n, const double *a, const double *b, double *c, int trans) {
    cblas_dgemm(CblasColMajor, trans ? CblasTrans : CblasNoTrans, CblasNoTrans,
                n,n,n,1.0,a,n,b,n,0.0,c,n);
}

int main(int argc, char **argv) {
    if (argc != 2 || (strcmp(argv[1],"512") && strcmp(argv[1],"1024"))) return 2;
    int n = atoi(argv[1]);
    size_t count = (size_t)n*n;
    double *a = calloc(count,sizeof(*a)), *b = calloc(count,sizeof(*b)), *c = calloc(count,sizeof(*c));
    if (!a || !b || !c) return 1;
    for (size_t i=0; i<count; i++) {
        a[i] = (int)((17*(i%n)+19*(i/n))%23)-11;
        b[i] = (int)((13*(i%n)+7*(i/n))%17)-8;
    }
    Dl_info lib = {0};
    if (!dladdr((const void *)cblas_dgemm,&lib) || !lib.dli_fname) return 1;
    const char *limit = getenv("VECLIB_MAXIMUM_THREADS");
    printf("# library=%s symbol=%s requested_threads=%s\n",lib.dli_fname,
           lib.dli_sname ? lib.dli_sname : "unknown",limit ? limit : "unset");
    puts("order,transpose,pass,calls,wall_s,process_cpu_s,caller_cpu_s,checked_entries");
    for (int trans=0; trans<=1; trans++) {
        product(n,a,b,c,trans);
        // Exact integer values make this comparison independent of reduction order.
        for (int j=0;j<23;j++) for (int i=0;i<29;i++) {
            int row=(19*i+5*j) % n, col=(37*j+3*i) % n, expected=0;
            for (int k=0;k<n;k++)
                expected += (int)a[trans ? k+row*n : row+k*n]*(int)b[k+col*n];
            if (c[row+col*n] != expected) { fputs("DGEMM output mismatch\n",stderr); return 1; }
        }
        for (int pass=1; pass<=3; pass++) {
            double wall=seconds(CLOCK_MONOTONIC), process=seconds(CLOCK_PROCESS_CPUTIME_ID);
            double caller=seconds(CLOCK_THREAD_CPUTIME_ID);
            int calls=0;
            do { product(n,a,b,c,trans); calls++; } while (seconds(CLOCK_MONOTONIC)-wall<0.5);
            caller=seconds(CLOCK_THREAD_CPUTIME_ID)-caller;
            process=seconds(CLOCK_PROCESS_CPUTIME_ID)-process;
            wall=seconds(CLOCK_MONOTONIC)-wall;
            printf("%d,%d,%d,%d,%.9f,%.9f,%.9f,%d\n",n,trans,pass,calls,wall,process,caller,23*29);
        }
    }
    free(a);free(b);free(c);
    return 0;
}
