//! Stable C ABI around Delirium's real skate-host Session. No substitute physics.
use skate_host::bridge::{Controls, Pose, Session};
mod skate_rails; // copied verbatim from the matching Delirium room source at build time
use std::{ffi::{c_char, CStr}, path::PathBuf, sync::mpsc::{self, SyncSender, Receiver, TryRecvError}, thread};
const BONE_NAMES: [&str; 24] = ["HIPS","SPINE","NECK","HEAD","LEFTSHOULDER","LEFTARM","LEFTFOREARM","LEFTHAND","RIGHTSHOULDER","RIGHTARM","RIGHTFOREARM","RIGHTHAND","LEFTUPLEG","LEFTLEG","LEFTFOOT","LEFTTOEBASE","RIGHTUPLEG","RIGHTLEG","RIGHTFOOT","RIGHTTOEBASE","SPINE1","SPINE2","LEFTTOE","RIGHTTOE"];
// Packet: state flags, velocity and spin, 24 xyz bone world points, 7 full board matrices.
const PACKET: usize = 8 + BONE_NAMES.len()*3 + 7*16 + 14;
enum Job { Step(f32,Controls), Mount([f32;3],f32) }
struct Frame { values: [f32; PACKET], state: String, trick: String, tick: u64 }
#[cfg(not(target_os="emscripten"))]
struct Handle { jobs: SyncSender<Job>, result: Receiver<Result<Frame,String>>, frame: Option<Frame>, busy: bool, error: String }
#[cfg(target_os="emscripten")]
struct Handle { session: Session, acc: f32, frame: Option<Frame>, busy: bool, error: String }
fn frame(p: Pose) -> Frame {
    let mut v = [0.;PACKET];
    let foot = p.state.starts_with("Biped") || p.state == "OffBoardPushing";
    let bail = p.state.contains("Wipeout") || p.state.contains("Bail");
    v[0] = if foot {1.} else {0.}; v[1] = if bail {1.} else {0.};
    v[2..5].copy_from_slice(&p.velocity.to_array()); v[5..8].copy_from_slice(&p.spin.to_array());
    for (i,n) in BONE_NAMES.iter().enumerate() {
        let pos = p.names.iter().position(|x| x.eq_ignore_ascii_case(n)).and_then(|k|p.bones.get(k)).map(|b| p.root.transform_point3(b.w_axis.truncate()).to_array());
        v[8+i*3..11+i*3].copy_from_slice(&pos.unwrap_or([1.0e20;3]));
    }
    for i in 0..7 { if let Some(m)=p.board.get(i) {v[80+i*16..96+i*16].copy_from_slice(&m.to_cols_array());} }
    if let Some((at,basis,fov))=p.camera {v[192]=1.;v[193..196].copy_from_slice(&at.to_array());v[196..205].copy_from_slice(&basis.to_cols_array());v[205]=fov;}
    Frame{values:v,state:p.state,trick:p.trick,tick:p.tick}
}
fn open_session(root:PathBuf,tri:Vec<[[f32;3];3]>,spawn:[f32;3],yaw:f32) -> Result<Session,String> {
    // Original Delirium's ledge discovery expects inches in Z-up room coordinates.
    let to_room = |p:[f32;3]| bevy::math::Vec3::new(p[0],-p[2],p[1]) / 0.0254;
    let tris: Vec<[bevy::math::Vec3;3]> = tri.iter().map(|t| t.map(to_room)).collect();
    let (rails,_) = skate_rails::find(&tris);
    let rails = rails.into_iter().map(|r| r.into_iter().map(|p| [p.x*0.0254,p.z*0.0254,-p.y*0.0254]).collect()).collect();
    Session::new(&root,tri,rails,spawn,yaw)
}
#[cfg(not(target_os="emscripten"))]
fn run(root:PathBuf,tri:Vec<[[f32;3];3]>,_rails:Vec<Vec<[f32;3]>>,spawn:[f32;3],yaw:f32,jobs:Receiver<Job>,out:SyncSender<Result<Frame,String>>) -> Result<(),String> {
    let mut s=open_session(root,tri,spawn,yaw)?;
    if out.send(Ok(frame(s.activate(spawn,yaw)?))).is_err(){return Ok(())}
    let mut acc=0.;
    while let Ok(job)=jobs.recv(){
        let p=match job {
            Job::Mount(at,yaw)=>{acc=0.;s.activate(at,yaw)?},
            Job::Step(dt,c)=>{acc=(acc+dt).min(0.15);let period=s.period();if !period.is_finite() || period<=0.{return Err("Invalid native period".into())}while acc>=period{s.tick(c)?;acc-=period;}s.pose()}
        };
        if out.send(Ok(frame(p))).is_err(){break;}
    } Ok(())
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_open(root:*const c_char,tri:*const f32,nt:i32,rail:*const f32,nr:i32,spawn:*const f32,yaw:f32)->*mut Handle {
    if root.is_null()||tri.is_null()||spawn.is_null()||nt<1||nt>20000||nr<0||nr>10000||(nr>0&&rail.is_null()){return std::ptr::null_mut()}
    let root=PathBuf::from(unsafe{CStr::from_ptr(root)}.to_string_lossy().into_owned());
    let tri=unsafe{std::slice::from_raw_parts(tri,nt as usize*9)}.chunks_exact(9).map(|x|[[x[0],x[1],x[2]],[x[3],x[4],x[5]],[x[6],x[7],x[8]]]).collect();
    let rails: Vec<Vec<[f32;3]>>=if nr==0{vec![]}else{unsafe{std::slice::from_raw_parts(rail,nr as usize*6)}.chunks_exact(6).map(|x|vec![[x[0],x[1],x[2]],[x[3],x[4],x[5]]]).collect()};
    let at=unsafe{std::slice::from_raw_parts(spawn,3)};let at=[at[0],at[1],at[2]];
    #[cfg(target_os="emscripten")]
    {
        let _=rails;
        let Ok(mut session)=open_session(root,tri,at,yaw) else{return std::ptr::null_mut()};
        let Ok(p)=session.activate(at,yaw) else{return std::ptr::null_mut()};
        return Box::into_raw(Box::new(Handle{session,acc:0.,frame:Some(frame(p)),busy:true,error:String::new()}));
    }
    #[cfg(not(target_os="emscripten"))]
    {
    let (tx,rx)=mpsc::sync_channel(1);let (out,result)=mpsc::sync_channel(1);
    if thread::Builder::new().name("godot-skate".into()).stack_size(32<<20).spawn(move||{
        let r=std::panic::catch_unwind(std::panic::AssertUnwindSafe(||run(root,tri,rails,at,yaw,rx,out.clone())));
        match r {Ok(Err(e))=>{let _=out.send(Err(e));},Err(_)=>{let _=out.send(Err("Skate runtime panicked".into()));},_=>{}}
    }).is_err(){return std::ptr::null_mut()}
    Box::into_raw(Box::new(Handle{jobs:tx,result,frame:None,busy:true,error:String::new()}))
    }
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_poll(h:*mut Handle,out:*mut f32,cap:i32)->i32 {
    let Some(h)=(unsafe{h.as_mut()}) else{return -1};if cap<PACKET as i32||out.is_null(){return -1}
    #[cfg(target_os="emscripten")]
    {if !h.busy{return 0}h.busy=false;}
    #[cfg(not(target_os="emscripten"))]
    match h.result.try_recv(){Ok(Ok(f))=>{h.frame=Some(f);h.busy=false;},Ok(Err(e))=>{h.error=e;return -1;},Err(TryRecvError::Empty)=>return 0,Err(TryRecvError::Disconnected)=>{h.error="Skate worker disconnected".into();return -1;}}
    if let Some(f)=&h.frame{unsafe{std::ptr::copy_nonoverlapping(f.values.as_ptr(),out,PACKET)};PACKET as i32}else{0}
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_step(h:*mut Handle,dt:f32,buttons:i32,lt:i32,rt:i32,lx:i32,ly:i32,rx:i32,ry:i32)->i32 {
    let Some(h)=(unsafe{h.as_mut()}) else{return -1};if h.busy{return 0}
    let c=Controls{buttons:buttons as u16,triggers:[lt.clamp(0,255) as u8,rt.clamp(0,255) as u8],left:[lx.clamp(-32767,32767) as i16,ly.clamp(-32767,32767) as i16],right:[rx.clamp(-32767,32767) as i16,ry.clamp(-32767,32767) as i16]};
    #[cfg(target_os="emscripten")]
    {
        h.acc=(h.acc+dt.clamp(0.,0.15)).min(0.15);
        let period=h.session.period();
        if !period.is_finite()||period<=0.{h.error="Invalid native period".into();return -1}
        while h.acc>=period{if let Err(e)=h.session.tick(c){h.error=e;return -1}h.acc-=period;}
        h.frame=Some(frame(h.session.pose()));h.busy=true;return 1;
    }
    #[cfg(not(target_os="emscripten"))]
    {if h.jobs.try_send(Job::Step(dt.clamp(0.,0.15),c)).is_err(){return -1}h.busy=true;1}
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_mount(h:*mut Handle,at:*const f32,yaw:f32)->i32 {
    let Some(h)=(unsafe{h.as_mut()}) else{return -1};if h.busy||at.is_null(){return 0}
    let v=unsafe{std::slice::from_raw_parts(at,3)};
    #[cfg(target_os="emscripten")]
    {h.acc=0.;match h.session.activate([v[0],v[1],v[2]],yaw){Ok(p)=>{h.frame=Some(frame(p));h.busy=true;1},Err(e)=>{h.error=e;-1}}}
    #[cfg(not(target_os="emscripten"))]
    {if h.jobs.try_send(Job::Mount([v[0],v[1],v[2]],yaw)).is_err(){return -1}h.busy=true;1}
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_info(h:*const Handle,which:i32,out:*mut c_char,cap:i32)->i32 {
    let Some(h)=(unsafe{h.as_ref()}) else{return -1};if cap<1||out.is_null(){return -1}
    let s=match which{0=>h.frame.as_ref().map_or("",|f|f.state.as_str()),1=>h.frame.as_ref().map_or("",|f|f.trick.as_str()),_=>h.error.as_str()};let n=s.len().min(cap as usize-1);unsafe{std::ptr::copy_nonoverlapping(s.as_ptr(),out.cast(),n);*out.add(n)=0;}n as i32
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_close(h:*mut Handle){if !h.is_null(){drop(unsafe{Box::from_raw(h)})}}
#[unsafe(no_mangle)]
pub extern "C" fn skate_abi()->i32{1}

/// Native simulation tick of the last completed frame.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn skate_net_tick(h:*const Handle)->i64 {
    (unsafe{h.as_ref()}).and_then(|h|h.frame.as_ref()).map_or(-1,|f|f.tick.min(i64::MAX as u64) as i64)
}

// The host uses skate_* exports, never Android NativeActivity. Bevy's transitive
// android-activity glue nevertheless references this symbol on Android.
#[cfg(target_os = "android")]
#[unsafe(no_mangle)]
pub extern "C" fn android_main(_app: *mut core::ffi::c_void) {}
