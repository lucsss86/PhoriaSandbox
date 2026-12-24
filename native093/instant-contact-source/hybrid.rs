//! Godot compatibility API for the actual upstream 0.9.3 SDK.
use crate::*;
mod protection;
use protection::*;
#[unsafe(no_mangle)] pub extern "C" fn nm_core_version()->i32{903}
#[unsafe(no_mangle)] pub extern "C" fn nm_number_schema()->i32{1107}
#[unsafe(no_mangle)] pub extern "C" fn nm_numbers_are_provisional()->i32{delirium_data::kv::own() as i32}
#[unsafe(no_mangle)] pub unsafe extern "C" fn nm_unlock_own(profile:*const c_char)->i32{
    match delirium_data::kv::unlock_own(unsafe{text(profile)}){
        Ok(missing)=>missing.len() as i32,Err(e)=>fail(NM_E_PARSE,format!("nm_unlock_own: {e}"))}
}
/// Public no-game fork's authored fixture. The host may instead load its own
/// private Fred profile using the original nm_init_character entrypoint.
#[unsafe(no_mangle)] pub unsafe extern "C" fn nm_own_character(buf:*mut c_char,len:i32)->i32{
    unsafe{put(include_str!("homer-own.json"),buf,len)}
}

#[derive(Default)]
pub(crate) struct NativeNetwork {
    enabled:bool,external_lock:bool,hazard:Option<(i32,[f32;14])>,age:f32,
    arms:[PlacementState;2],hazard_state:HazardState,shield:ShieldManagement,
    stable:f32,restore_supported:f32,down:f32,pose_owned:bool,
    restore_latched:bool,was_balancing:bool,arm_targets:[Option<nm::ProtectionTarget>;2],arm_weights:[f32;2],
    pose_before:Vec<Transform>,pose_written:Vec<Transform>,follow_before:Vec<(String,f32)>,follow_written:Vec<(String,f32)>,
    shield_pose:Vec<Transform>,status:[f32;12],
}

/// Status: state, support, left/right placement, shield upper/lower, hazard
/// level, time to impact, get-up request, shield-pose-missing, external/native
/// ownership lock, shield yaw. States 0 idle,1 disturbed,2 airborne,3 fallen,4 get-up.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_agent_network_status(a:*const NmAgent,out:*mut f32,len:i32)->i32{
    let a=agent_ref!(a);if out.is_null()||len<12{return fail(NM_E_ARG,"network status requires 12 floats")}
    unsafe{std::ptr::copy_nonoverlapping(a.more.network.status.as_ptr(),out,12)};12
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_agent_network_enable(a:*mut NmAgent,on:i32)->i32{
    let a=agent!(a);if a.build.parts.len()!=21{return fail(NM_E_STATE,"native network currently requires the Fred 21-part layout")}
    if on==0{release_pose(a);}
    a.more.network.enabled=on!=0;
    // The authored automatic dodge is never part of this network.
    a.more.xr&=!NM_XR_DODGE;
    if on==0{a.agent.set_protection_targets([None;2]);a.more.network.hazard=None}
    0
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_agent_network_lock(a:*mut NmAgent,locked:i32)->i32{
    let a=agent!(a);if locked!=0{release_pose(a);}
    a.more.network.external_lock=locked!=0;
    if locked!=0{a.agent.set_protection_targets([None;2])}0
}
/// Z-up, world space: target[3], outward normal[3], point velocity[3], mass,
/// impact time, active danger, passive importance, unbraceable-hazards flag.
/// Geometry/perception is supplied by the host; this is not a port of the full
/// original ImpactPredictor collision-query subsystem.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_agent_network_hazard(a:*mut NmAgent,id:i32,packet:*const f32,len:i32)->i32{
    let a=agent!(a);
    if packet.is_null(){a.more.network.hazard=None;return 0}
    if len!=14{return fail(NM_E_ARG,"network hazard requires 14 floats")}
    let p=unsafe{std::slice::from_raw_parts(packet,14)};
    if !p.iter().all(|f|f.is_finite())||p[9]<0.0||p[10]<0.0||!(0.0..=1.0).contains(&p[11])||!(0.0..=1.0).contains(&p[12]){
        return fail(NM_E_ARG,"invalid network hazard")
    }
    let mut p:[f32;14]=p.try_into().unwrap();
    for x in &mut p[0..3]{*x/=a.u.len()}
    for x in &mut p[6..9]{*x/=a.u.len()/a.u.time()}
    p[9]/=a.u.mass();p[10]/=a.u.time();
    a.more.network.hazard=Some((id,p));a.more.network.age=0.0;0
}
/// Optional explicit shield pose, in the native 21-part transform format.
/// It must come from the intended pose asset or be deliberately authored by
/// the caller. The SDK never fabricates a Morpheme ShieldPose from NMBrace.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_agent_network_shield_pose(a:*mut NmAgent,pose:*const f32,parts:i32)->i32{
    let a=agent!(a);
    if pose.is_null(){a.more.network.shield_pose.clear();return 0}
    if parts!=21{return fail(NM_E_ARG,"shield pose needs 21 native transforms")}
    let v=unsafe{std::slice::from_raw_parts(pose,147)};
    if !v.iter().all(|x|x.is_finite()){return fail(NM_E_ARG,"nonfinite shield pose")}
    let mut f=Vec::new();
    for row in v.chunks_exact(7){
        let q=Quat::from_xyzw(row[3],row[4],row[5],row[6]);
        if q.length_squared()<1e-8{return fail(NM_E_ARG,"invalid shield quaternion")}
        f.push(Transform::from_translation(Vec3::from_slice(&row[..3])/a.u.len()).with_rotation(q.normalize()));
    }
    let root=f[0];
    for t in &mut f{t.translation=root.rotation.inverse()*(t.translation-root.translation);t.rotation=root.rotation.inverse()*t.rotation}
    a.more.network.shield_pose=f;0
}

// Release only the pose and follows that still match this owner's writes.
// A foreign controller's incoming pose or changed weights are left untouched.
fn release_pose(a:&mut NmAgent){
    let n=&mut a.more.network;
    if !n.pose_owned{return}
    if a.agent.incoming==n.pose_written{
        a.agent.incoming=std::mem::take(&mut n.pose_before);
        for written in &n.follow_written{
            if a.agent.follow.iter().any(|f|f==written){
                a.agent.follow.retain(|f|f!=written);
                if let Some(old)=n.follow_before.iter().find(|f|f.0==written.0){a.agent.follow.push(old.clone());}
            }
        }
    }
    n.pose_owned=false;n.pose_written.clear();n.follow_written.clear();n.follow_before.clear();n.pose_before.clear();
}

pub(crate) fn network_step(a:&mut NmAgent,w:&NmWorld,dt:f32){
    release_pose(a);
    let mut net=std::mem::take(&mut a.more.network);
    let lock=net.external_lock||a.dead||a.mode==NM_MODE_FOLLOW||a.shot.is_some()||a.blast.is_some()||a.fire.is_some()
        ||a.grab.is_some()||a.tackle.is_some()||a.fall.is_some()||a.shock>0.0||a.more.pose.is_some()||a.more.script.is_some()
        ||a.more.sit.is_some()||a.more.learned.is_some()||a.more.walk.is_some()||!a.more.leash.is_empty()
        ||a.agent.protection_native_task_busy();
    net.status=[0.0;12];net.status[10]=lock as u8 as f32;net.age+=dt;
    a.agent.set_protection_targets([None;2]);
    if !net.enabled||lock{
        // Do not issue stop messages or remove another owner's follows.
        net.stable=0.0;net.down=0.0;net.arm_targets=[None;2];net.arm_weights=[0.0;2];
        net.was_balancing=a.agent.balancing()&&!a.agent.fallen;
        a.more.network=net;return;
    }
    let frames:Vec<_>=a.agent.doll.frames().collect();
    if frames.len()!=21{a.more.network=net;return}
    let up=(frames[12].translation-frames[0].translation).normalize_or(Vec3::Z);
    let right=(frames[18].translation-frames[14].translation).normalize_or(Vec3::X);
    let forward=up.cross(right).normalize_or(Vec3::Y);
    let feet=[3usize,6].into_iter().any(|k|a.agent.doll.recovery_foot_contact(k,frames[k].translation));
    let supported=feet&&up.z>0.72&&frames[0].translation.z-frames[3].translation.z.min(frames[6].translation.z)>0.32;
    let (_,velocity)=a.agent.doll.com();
    let spin=a.agent.doll.vel(0).1.length();
    net.stable=if supported&&velocity.length()<0.8{net.stable+dt}else{0.0};
    let body=a.agent.doll.collided(&[0,1,2,4,5,7,8,9,10,11,12,13,14,15,16,17,18,19,20]);
    net.down=if !supported&&body&&velocity.length()<0.85&&spin<1.0{net.down+dt}else{0.0};
    net.status[0]=if supported{if net.stable>=0.2{0.0}else{1.0}}else if !feet&&!body{2.0}else if net.down>=0.35{4.0}else{3.0};
    net.status[1]=supported as u8 as f32;net.status[8]=(net.status[0]==4.0) as u8 as f32;
    // Instant same-body catch: genuine native foot contact near walkable ground.
    // Distinguish a new landing/raised stance from a DBM failure on the same
    // support episode. Never repeatedly restart a balancer that chose to fall.
    let pelvis=frames[0].translation;
    let foot_ok=|k:usize| {
        let p=frames[k].translation;
        a.agent.doll.recovery_foot_contact(k,p)
            && pelvis.z-p.z>0.28
            && (pelvis-p).with_z(0.0).length()<0.78
    };
    let recovery_support=(foot_ok(3)||foot_ok(6))&&up.z>0.58
        && a.agent.doll.gone&((1u32<<1)|(1u32<<2)|(1u32<<4)|(1u32<<5)|(1u32<<12))==0
        && velocity.with_z(0.0).length()<4.5 && velocity.z.abs()<7.5 && spin<5.0;
    let balancing_now=a.agent.balancing()&&!a.agent.fallen;
    if net.was_balancing&&a.agent.fallen&&recovery_support{net.restore_latched=true;}
    // No delay on the first attempt; only hysteresis for repeated failed
    // attempts. A substantial posture change or real loss of foot contact
    // allows a new catch, while ordinary foot contact chatter cannot.
    if !feet || up.z<0.42 || pelvis.z-frames[3].translation.z.min(frames[6].translation.z)<0.22{
        net.restore_supported+=dt;
        if up.z<0.42||net.restore_supported>=0.08{net.restore_latched=false;}
    }else{net.restore_supported=0.0;}
    if recovery_support&&a.agent.fallen&&!net.restore_latched {
        net.restore_latched=true;
        a.agent.body_balance_stop();a.agent.fallen=false;
        with_tp(|tp|nm::task_balance(&mut a.agent,&a.build,&w.0,tp,"*",None,false));
    }
    net.was_balancing=balancing_now || (a.agent.balancing()&&!a.agent.fallen);
    // Balance gets priority continuously, not as an on/off shield switch.
    let stepping=a.agent.balance_steps().is_some_and(|(_,n)|n!=0);
    let lean=((0.93-up.z)/0.40).clamp(0.0,1.0);
    let motion=(velocity.with_z(0.0).length()/3.0).clamp(0.0,1.0);
    let turn=(spin/5.0).clamp(0.0,1.0);
    let demand=(lean*0.72+motion*0.24+turn*0.20+if stepping{0.30}else{0.0}).clamp(0.0,1.0);
    let budget=if a.agent.balancing(){1.0-demand}else{1.0};
    let hazard=net.hazard.filter(|_|net.age<0.25);
    let mut targets=[None;2];
    let mut shield_importance=0.0;let mut shield_direction=Vec3::ZERO;
    if let Some((id,p))=hazard{
        let target=Vec3::from_slice(&p[0..3]);let normal=Vec3::from_slice(&p[3..6]).normalize_or(-forward);
        let object_velocity=Vec3::from_slice(&p[6..9]);
        let chest=(frames[14].translation+frames[18].translation)*0.5;
        let output=hazard_response(&mut net.hazard_state,HazardInput{
            id,impact:target,centre:target,velocity:object_velocity,point_velocity:object_velocity,
            protect_velocity:velocity,body_velocity:velocity,normal,mass:p[9],body_mass:a.agent.doll.mass(),
            time:p[10],danger:p[11],impact_speed:(object_velocity-velocity).length(),angular_speed:spin,
            chest,up,not_braceable:p[13]!=0.0},dt);
        net.status[6]=output.hazardousness;net.status[7]=output.time_to_impact;
        shield_importance=output.shield;shield_direction=output.direction;
        {
            for side in 0..2{
                let (shoulder,elbow,hand)=if side==0{(14,15,16)}else{(18,19,20)};
                let shoulder_pos=frames[shoulder].translation;
                let length=shoulder_pos.distance(frames[elbow].translation)+frames[elbow].translation.distance(frames[hand].translation);
                let o=placement(&mut net.arms[side],PlacementInput{
                    target,normal,target_velocity:object_velocity,importance:p[12],shoulder:shoulder_pos,chest,forward,up,right,
                    hand:frames[hand].translation,hand_velocity:a.agent.doll.vel(hand).0,
                    palm_normal:frames[hand].rotation*Vec3::Y,reach_base:shoulder_pos,length,max_extension:0.82,normal_drive:1.0,constrained:false});
                // Keep compact protection even for a distant predicted impact or
                // a full shield request without the original shield pose asset.
                let fallback=(output.shield>0.0 || (p[11]>0.10&&o.importance<0.05))&&net.shield_pose.is_empty();
                if fallback{
                    let toward=(target-chest).normalize_or(forward);
                    let flat=(toward-up*toward.dot(up)).normalize_or(forward);
                    let side_sign=if side==0{-1.0}else{1.0};
                    let height=(toward.dot(up)*0.22+0.10).clamp(-0.20,0.27);
                    let guard=chest+flat*0.27+up*height+right*side_sign*0.12;
                    let pos=shoulder_pos+(guard-shoulder_pos).clamp_length_max(length*0.78);
                    targets[side]=Some(nm::ProtectionTarget{position:pos,normal,velocity:Vec3::ZERO,importance:p[12].max(output.shield*0.78).clamp(0.0,1.0)});
                }else if output.shield<1.0&&o.importance>0.0{
                    targets[side]=Some(nm::ProtectionTarget{position:o.position,normal:o.normal,velocity:o.velocity,importance:o.importance});
                }
            }
        }
    }
    // Smooth each physical arm independently; give corrective stepping a
    // quick release and let a persistent threat raise the arms again afterward.
    for side in 0..2{
        let desired=targets[side].map_or(0.0,|t|t.importance)*budget;
        if let Some(t)=targets[side]{net.arm_targets[side]=Some(t);}
        let rate=if demand>0.50&&desired<net.arm_weights[side]{18.0}else if desired>net.arm_weights[side]{13.0}else{5.0};
        net.arm_weights[side]+=(desired-net.arm_weights[side])*(1.0-(-rate*dt).exp());
        targets[side]=net.arm_targets[side].filter(|_|net.arm_weights[side]>0.015).map(|mut t|{t.importance=net.arm_weights[side];t});
        net.status[2+side]=targets[side].map_or(0.0,|t|t.importance);
        if targets[side].is_none(){net.arm_targets[side]=None;}
    }
    let mut shield=shield_management(&mut net.shield,shield_direction,shield_importance,supported,forward,right,up,1.0,dt);
    shield.upper*=budget;shield.lower*=if a.agent.balancing(){0.0}else{budget};
    net.status[4]=shield.upper;net.status[5]=shield.lower;net.status[11]=shield.yaw;
    if shield.upper>0.0{
        if net.shield_pose.len()==21{
            net.pose_before=a.agent.incoming.clone();
            net.follow_before=a.agent.follow.iter().filter(|f|["ua","un","us","lb"].contains(&f.0.as_str())).cloned().collect();
            let root=frames[0];a.agent.incoming=net.shield_pose.iter().map(|t|Transform{
                translation:root.translation+root.rotation*t.translation,rotation:root.rotation*t.rotation,scale:Vec3::ONE}).collect();
            for (mask,weight) in [("ua",shield.upper),("un",shield.upper),("us",shield.lower),("lb",shield.lower)]{
                a.agent.follow.retain(|f|f.0!=mask);if weight>0.0{a.agent.follow.push((mask.into(),weight))}
            }
            net.follow_written=a.agent.follow.iter().filter(|f|["ua","un","us","lb"].contains(&f.0.as_str())).cloned().collect();
            net.pose_written=a.agent.incoming.clone();net.pose_owned=true;
        }else{net.status[9]=1.0} // Explicit unmet pose input, never a brace substitute.
    }
    a.agent.set_protection_targets(targets);a.more.network=net;
}

/// Diagnostic math entrypoint used by original-source differential tests.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_protection_placement_math(input:*const f32,len:i32,out:*mut f32,capacity:i32)->i32{
    if input.is_null()||out.is_null()||len!=42||capacity<15{return fail(NM_E_ARG,"placement math: 42 in / 15 out")}
    let p=unsafe{std::slice::from_raw_parts(input,42)};
    if !p.iter().all(|f|f.is_finite())||p[36]<=0.0||p[37]<0.0{return fail(NM_E_ARG,"invalid placement inputs")}
    let v=|i|Vec3::from_slice(&p[i..i+3]);let mut s=PlacementState{in_range:p[40]!=0.0};
    let o=placement(&mut s,PlacementInput{target:v(0),normal:v(3),target_velocity:v(6),shoulder:v(9),chest:v(12),forward:v(15),up:v(18),right:v(21),hand:v(24),hand_velocity:v(27),palm_normal:v(30),reach_base:v(33),length:p[36],max_extension:p[37],importance:p[38],constrained:p[39]!=0.0,normal_drive:p[41]});
    let f=[o.position.x,o.position.y,o.position.z,o.normal.x,o.normal.y,o.normal.z,o.velocity.x,o.velocity.y,o.velocity.z,o.importance,o.normal_weight,o.wrist_reduction,o.gravity,o.drive_compensation,s.in_range as u8 as f32];
    unsafe{std::ptr::copy_nonoverlapping(f.as_ptr(),out,15)};15
}

/// Diagnostic original HeadAvoid update calculation (no pose/force writes).
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_protection_head_math(input:*const f32,len:i32,out:*mut f32,capacity:i32)->i32{
    if input.is_null()||out.is_null()||len!=13||capacity<4{return fail(NM_E_ARG,"head math: 13 in / 4 out")}
    let p=unsafe{std::slice::from_raw_parts(input,13)};
    if !p.iter().all(|x|x.is_finite())||p[10]<=0.0||p[11]<0.0{return fail(NM_E_ARG,"invalid head inputs")}
    let v=|i|Vec3::from_slice(&p[i..i+3]);let mut s=HeadAvoid{importance:p[12]};
    let (shift,importance)=head_avoid(&mut s,v(0),v(3),v(6),p[9],p[10],p[11]);
    let values=[shift.x,shift.y,shift.z,importance];unsafe{std::ptr::copy_nonoverlapping(values.as_ptr(),out,4)};4
}
