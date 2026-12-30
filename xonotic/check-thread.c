#include "thread_quartz.c"
#include <stdio.h>

static Thread_Atomic ticks;
static Thread_SpinLock lock;
static void *gate;
static int total;

static int worker(void *unused) {
    for (int i = 0; i < 8; i++) {
        Thread_WaitBarrier(gate);
        Thread_AtomicLock(&lock);
        total++;
        Thread_AtomicUnlock(&lock);
        Thread_AtomicIncRef(&ticks);
    }
    return 42;
}
int main(void) {
    gate = Thread_CreateBarrier(2);
    void *mutex = Thread_CreateMutex();
    if (!gate || !mutex || Thread_LockMutex(mutex) || Thread_LockMutex(mutex)) return 1;
    if (Thread_UnlockMutex(mutex) || Thread_UnlockMutex(mutex)) return 2;
    Thread_DestroyMutex(mutex);
    void *child = Thread_CreateThread(worker, NULL);
    if (!child) return 3;
    worker(NULL);
    if (Thread_WaitThread(child, -1) != 42) return 4;
    Thread_DestroyBarrier(gate);
    if (total != 16 || Thread_AtomicGet(&ticks) != 16) return 5;
    printf("DarkPlaces threads passed\n");
    return 0;
}
