//! Native Hall of Meat injury accumulator, adapted from upstream Delirium 0.9.3
//! delirium-room/src/main.rs Meat::{hurt,level}, HOM_PART and meat_tick.
//! Host supplies the original retail table and measured native pose/velocity hits.
//! Scored damage is not physical severing. No changes to Skate locomotion.
const PARTS:[usize;25]=[12,11,16,15,14,13,20,19,18,17,10,9,8,7,3,3,2,1,6,6,5,4,0,12,0];
pub struct Hom { rows:[[f32;20];25],sum:[f32;25],peak:[f32;25] }
impl Hom {
    fn hurt(&mut self,r:usize,d:f32,from:Option<usize>,depth:u32){
        if depth>25 || d<=0.1 {return}
        self.sum[r]+=d;self.peak[r]=self.peak[r].max(self.sum[r]);
        for i in 0..4{
            let n=self.rows[r][i*2] as i32;let f=self.rows[r][i*2+1];
            if (0..25).contains(&n)&&Some(n as usize)!=from&&d*f>0.1{
                self.hurt(n as usize,d*f,Some(r),depth+1);
            }
        }
    }
    fn level(&self,r:usize)->i32 {
        (0..6).rev().find(|&k|{let t=self.rows[r][9+2*k];t>0.0&&self.peak[r]>t}).map_or(-1,|k|k as i32)
    }
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_hom_create(table:*const f32,n:i32)->*mut Hom{
    if table.is_null()||n!=500{return std::ptr::null_mut()}
    let input=unsafe{std::slice::from_raw_parts(table,500)};
    if !input.iter().all(|x|x.is_finite()){return std::ptr::null_mut()}
    let rows:[[f32;20];25]=std::array::from_fn(|r|input[r*20..r*20+20].try_into().unwrap());
    for row in &rows{for i in 0..4{if row[i*2]< -1.0 || row[i*2]>=25.0 || row[i*2].fract()!=0.0 || !(0.0..=1.0).contains(&row[i*2+1]){return std::ptr::null_mut()}}}
    Box::into_raw(Box::new(Hom{rows,sum:[0.;25],peak:[0.;25]}))
}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_hom_destroy(h:*mut Hom){if !h.is_null(){drop(unsafe{Box::from_raw(h)})}}
#[unsafe(no_mangle)]
pub unsafe extern "C" fn nm_hom_step(h:*mut Hom,hits:*const f32,n:i32,damage:f32,out:*mut f32,cap:i32)->i32{
    let Some(h)=(unsafe{h.as_mut()}) else{return -1};
    if hits.is_null()||out.is_null()||n!=21||cap<50||!damage.is_finite()||!(0.0..=10.0).contains(&damage){return -1}
    let hit=unsafe{std::slice::from_raw_parts(hits,21)};
    if !hit.iter().all(|x|x.is_finite()&&*x>=0.0&&*x<=10000.0){return -1}
    for (r,&part) in PARTS.iter().enumerate(){if !matches!(r,14|18|23|24){let d=hit[part]*damage;if d>0.1{h.hurt(r,d,None,0)}}}
    for v in &mut h.sum{*v*=0.8}
    let result=unsafe{std::slice::from_raw_parts_mut(out,50)};
    for r in 0..25{result[r]=h.level(r) as f32;result[25+r]=h.peak[r];}
    50
}
