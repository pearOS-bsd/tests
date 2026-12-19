import lldb, threading, time

HDR = 0x7ff808788000
LOG = open('/tmp/tn.log', 'a')
FUNCS = {
    0x7ff8087934da: 'GetNodeFromURL',
    0x7ff8087b9182: 'TNodeFromFSNode',
    0x7ff8087efcfc: 'GetPermissions',
    0x7ff8087c2ef0: 'PathToNode',
    0x7ff808922942: 'FileIDScheme',
    0x7ff8087c2768: 'FileIDResolve',
    0x7ff80879cb5c: 'FindVolumeChild',
    0x7ff80879f18e: 'RootToStartup',
    0x7ff80890445e: 'SetupNode',
    0x7ff8087910da: 'RootGetter',
    0x7ff808790137: 'MakeComputerNode',
    0x7ff808792a36: 'VolumeListInit',
}
state = {}
SL = [0]


def log(s):
    LOG.write(s + '\n')
    LOG.flush()


def rd(p, a):
    e = lldb.SBError()
    v = p.ReadUnsignedFromMemory(a, 8, e)
    return v if e.Success() else None


def hx(v):
    return 'None' if v is None else '%#x' % v


def desc(frame, addr):
    res = lldb.SBCommandReturnObject()
    lldb.debugger.GetCommandInterpreter().HandleCommand('expression -O -l objc -- *(id *)%d' % addr, res)
    return res.GetOutput().strip().replace('\n', ' ')[:200]


def entry(frame, loc, d):
    t = frame.GetThread()
    p = t.GetProcess()
    pc = frame.GetPC() - SL[0]
    name = FUNCS.get(pc, hex(pc))
    r = lambda n: frame.FindRegister(n).GetValueAsUnsigned()
    rdi, rsi, rdx, rcx = r('rdi'), r('rsi'), r('rdx'), r('rcx')
    rsp = r('rsp')
    ret = rd(p, rsp)
    extra = ''
    if name == 'GetNodeFromURL':
        extra = ' url=' + desc(frame, rdi)
    elif name == 'GetPermissions':
        extra = ' rec=%s fsnode=%s' % (hx(rd(p, rdi)), hx(rd(p, rdi + 0x10)))
    elif name == 'TNodeFromFSNode':
        extra = ' p2=%s p2[0x38]=%s p3=%s p4=%s' % (hx(rsi), hx(rd(p, rsi + 0x38)), hx(rd(p, rdx)), hx(rcx))
    log('T%d > %s rdi=%#x rsi=%#x rdx=%#x rcx=%#x caller=%s%s' % (t.GetThreadID(), name, rdi, rsi, rdx, rcx, hx(ret - SL[0]), extra))
    if name in ('GetPermissions',):
        return False
    state.setdefault(t.GetThreadID(), []).append((name, rdi, rsi))
    bp = p.GetTarget().BreakpointCreateByAddress(ret)
    bp.SetOneShot(True)
    bp.SetThreadID(t.GetThreadID())
    bp.SetScriptCallbackFunction('lldbtn.ret')
    return False


def ret(frame, loc, d):
    t = frame.GetThread()
    p = t.GetProcess()
    st = state.get(t.GetThreadID(), [])
    if not st:
        return False
    name, rdi, rsi = st.pop()
    rax = frame.FindRegister('rax').GetValueAsUnsigned()
    log('T%d < %s rax=%#x *rdi=%s,%s *rsi=%s,%s' % (t.GetThreadID(), name, rax, hx(rd(p, rdi)), hx(rd(p, rdi + 8)), hx(rd(p, rsi)), hx(rd(p, rsi + 8))))
    return False


def setup(frame, loc, d):
    t = frame.GetThread().GetProcess().GetTarget()
    m = t.FindModule(lldb.SBFileSpec('DesktopServicesPriv'))
    if not m.IsValid():
        log('no DesktopServicesPriv module yet')
        return False
    SL[0] = m.GetObjectFileHeaderAddress().GetLoadAddress(t) - HDR
    log('slide %#x' % SL[0])
    for a in FUNCS:
        b = t.BreakpointCreateByAddress(a + SL[0])
        b.SetScriptCallbackFunction('lldbtn.entry')
    return False


def setup2():
    t = lldb.debugger.GetSelectedTarget()
    class F:
        def GetThread(self):
            return t.GetProcess().GetSelectedThread()
    fr = t.GetProcess().GetSelectedThread().GetSelectedFrame()
    setup(fr, None, None)


def __lldb_init_module(debugger, d):
    pass
