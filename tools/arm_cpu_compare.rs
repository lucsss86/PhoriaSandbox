use delirium_physics::*;
use delirium_physics::character::{nm_init_character,nm_build_from_character};
unsafe extern "C" {
 fn nm_unlock_own(profile:*const std::ffi::c_char)->i32;
 fn nm_own_character(buf:*mut std::ffi::c_char,len:i32)->i32;
}
use std::{ffi::CString,ptr,time::Instant};
fn main(){unsafe{
 assert!(nm_unlock_own(ptr::null())>=0);
 let n=nm_own_character(ptr::null_mut(),0);assert!(n>0);
 let mut json=vec![0 as std::ffi::c_char;n as usize+1];assert!(nm_own_character(json.as_mut_ptr(),json.len() as i32)>0);
 assert!(nm_init_character(json.as_ptr())>=0);
 let build=nm_build_from_character(json.as_ptr());assert!(!build.is_null());
 let set=CString::new("*").unwrap();let variant=std::env::args().nth(1).unwrap_or_default();
 for (name,count,fall) in [("floor_2",2,false),("floor_8",8,false),("impulse_2",2,true)]{
 for repeat in 0..3{
  let w=nm_world_create();assert!(!w.is_null());assert!(nm_world_add_floor(w,0.,0.,0.,60.)>=0);
  let mut actors=vec![];
  for i in 0..count{
   let a=nm_agent_create(build,[i as f32*2.,0.,0.].as_ptr(),0.,1.);assert!(!a.is_null());
   assert!(nm_agent_task_balance(a,w,set.as_ptr(),ptr::null())>=0);actors.push(a);
  }
  let mut times=vec![];let mut checksum=0u64;let mut frame=vec![0f32;21*7];
  for tick in 0..300{
   if fall&&tick==80{for &a in &actors{assert!(nm_agent_apply_impulse(a,0,[0.,0.,0.].as_ptr(),[0.,60.,30.].as_ptr())>=0);}}
   let start=Instant::now();assert!(nm_world_step_agents(w,actors.as_ptr(),count,1./60.,1)>=0);
   if tick>=60{times.push(start.elapsed().as_secs_f64()*1000.);}
   for &a in &actors{assert_eq!(nm_agent_get_part_transforms(a,frame.as_mut_ptr(),21),21);
    for &x in &frame{assert!(x.is_finite());checksum=checksum.rotate_left(5)^x.to_bits() as u64;}
   }
  }
  times.sort_by(f64::total_cmp);let mean=times.iter().sum::<f64>()/times.len() as f64;
  println!("{{\"variant\":\"{}\",\"case\":\"{}\",\"actors\":{},\"repeat\":{},\"ticks\":300,\"finite\":true,\"trace_hash\":\"{:016x}\",\"emulated_mean_ms\":{},\"emulated_p50_ms\":{},\"emulated_p95_ms\":{}}}",variant,name,count,repeat,checksum,mean,times[times.len()/2],times[times.len()*95/100]);
  for a in actors{nm_agent_destroy(a);}nm_world_destroy(w);
 }}
 nm_build_destroy(build);
}}
