/*
 *   Asciiverse: the TADS 3 OS network/thread layer for FrobTADS on Windows,
 *   built without TADSNET. FrobTADS keeps only the Unix layer
 *   (tads3/unix/osnetunix.h: pthreads, sockets), which Windows does not
 *   have, and dropped TADS's own dummy one. Without TADSNET the interpreter
 *   runs on one thread, and the parts it still compiles use only a counter
 *   (reference counts), a mutex (around them and the memory tracker) and
 *   the debugger's break event: those are given here, plain, as TADS's
 *   dummy layer did. The build copies this file to
 *   tads3/unix/osnetfrobwin.h; tads3/osifcnet.h includes it on Windows.
 */
#ifndef OSNETFROBWIN_H
#define OSNETFROBWIN_H

#ifdef TADSNET
#error "the TADS network layer is not available in the Windows build"
#endif

#include "osifcnet.h"
#include "t3std.h"

/* a counter: one thread, so a plain long */
class OS_Counter
{
public:
    OS_Counter(long c = 1) : cnt(c) { }

    long get() const { return cnt; }
    long inc() { return ++cnt; }
    long dec() { return --cnt; }

private:
    long cnt;
};

#include "vmrefcnt.h"

/* a mutex: one thread, so nothing to wait for */
class OS_Mutex: public CVmRefCntObj
{
public:
    OS_Mutex() { }
    void lock() { }
    int test() { return TRUE; }
    void unlock() { }
};

/* an event: nothing waits on one without threads */
class OS_Event: public CVmRefCntObj
{
public:
    OS_Event(int manual_reset) : manual_reset(manual_reset), cnt(0) { }
    void signal() { ++cnt; }
    void reset() { cnt = 0; }
    int test() { return cnt != 0; }

private:
    int manual_reset;
    int cnt;
};

#endif /* OSNETFROBWIN_H */
