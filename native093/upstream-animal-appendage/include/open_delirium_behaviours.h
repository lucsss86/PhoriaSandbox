/* Open Delirium++ hybrid additions. World coordinates are Z-up, native units.
 * Requires a 0.9.3 hybrid SDK built with this feature milestone. */
#ifndef OPEN_DELIRIUM_BEHAVIOURS_H
#define OPEN_DELIRIUM_BEHAVIOURS_H
#include "delirium_physics.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct NmAnimal NmAnimal;
NM_API int32_t nm_agent_hazard_awareness(NmAgent*, int32_t enabled, int32_t object_bracing);
/* enabled, shape ID, TTI, urgency, multiple threats, left/right phase,
 * hazard-free seconds. Phase 0 none, 1 intercept, 2 contact cushion. */
NM_API int32_t nm_agent_hazard_status(const NmAgent*, float* out, int32_t length);
NM_API int32_t nm_animal_count(void);
NM_API int32_t nm_animal_name(int32_t index, char* out, int32_t length);
/* controller: 0 authored upstream, 1 partial RDR2 reconstruction. */
NM_API NmAnimal* nm_animal_create(const NmWorld*, int32_t index, const float* xyz, float facing, int32_t controller);
NM_API void nm_animal_destroy(NmAnimal*);
NM_API int32_t nm_animal_step(NmAnimal*, const NmWorld*, float dt);
/* Return required float capacity when out is NULL; otherwise write xyz/xyzw. */
NM_API int32_t nm_animal_frames(const NmAnimal*, float* out, int32_t capacity);
NM_API int32_t nm_animal_hit(NmAnimal*, int32_t part, const float* xyz, const float* impulse, float damage);
NM_API int32_t nm_animal_set(NmAnimal*, const char* name, const char* value);
NM_API int32_t nm_animal_state(const NmAnimal*, char* out, int32_t length);

/* Optional host-owned appendage joints; unchanged native core topology. */
typedef struct NmAppendageJoint {
    int32_t parent_part;
    float parent_q[4], parent_w[3], child_q[4], child_w[3];
    float neutral_q[4], reaction_q[4];
    float stiffness, damping, max_torque, weight;
} NmAppendageJoint;
typedef struct NmAppendageDrive { float torque[3], weight; int32_t state; } NmAppendageDrive;
NM_API int32_t nm_agent_appendage_drives(const NmAgent*, const NmAppendageJoint*, NmAppendageDrive*, int32_t count);
NM_API int32_t nm_animal_move(NmAnimal*, float x, float y);
NM_API int32_t nm_animal_part_info(const NmAnimal*, int32_t part, float* out, int32_t capacity);
/* Original bundled 0.9.3 body (-1) or farm fixture (0..6), with stand profile. */
NM_API NmAnimal* nm_animal_create_upstream(const NmWorld*, int32_t index, const float* position, float facing);
NM_API int32_t nm_animal_apply_upstream_task(NmAnimal*, const char* selector, char* out, int32_t capacity);
/* Preview (apply=0) or dispatch (apply=1); JSON report of unsupported messages. */
NM_API int32_t nm_upstream_humanoid_task(NmAgent*, const NmWorld*, const char* selector, int32_t apply, char* out, int32_t capacity);
NM_API int32_t nm_animal_task_json(NmAnimal*, const char* json, char* out, int32_t capacity);

/* PSAnimateStable: optional authored muscle-drive layer. */
#define NM_PS_ADAPTIVE 0
#define NM_PS_BALANCER_PRIORITY 1
#define NM_PS_DEVELOPER 2
/* NULL/0 defaults: {1,12,1,.12,.18,4,.5,1}.
 * weight, stiffness (0 inherits), damping ratio, blend-in/out, target rad/s,
 * stale timeout (0 holds), Developer balance share; standard-character units. */
NM_API int32_t nm_agent_psanimate_configure(NmAgent*, int32_t mode, const float* params, int32_t length);
NM_API int32_t nm_agent_psanimate_pose(NmAgent*, const float* xyz_xyzw, int32_t parts);
NM_API int32_t nm_agent_psanimate_joint_count(const NmAgent*);
NM_API int32_t nm_agent_psanimate_joint_part(const NmAgent*, int32_t joint);
NM_API int32_t nm_agent_psanimate_base_angles(const NmAgent*, float* out, int32_t joint_capacity);
NM_API int32_t nm_agent_psanimate_angles(NmAgent*, const float* angle_triples, int32_t joints, int32_t additive);
NM_API int32_t nm_agent_psanimate_weights(NmAgent*, const float* weights, int32_t joints);
NM_API int32_t nm_agent_psanimate_stop(NmAgent*, int32_t immediate);
NM_API int32_t nm_agent_psanimate_lock(NmAgent*, int32_t locked);
NM_API int32_t nm_agent_psanimate_override_reactions(NmAgent*, int32_t on);
/* enabled, mode, balancing, driven joints, max weight, demand, age, reason bits */
NM_API int32_t nm_agent_psanimate_status(const NmAgent*, float* out, int32_t length);
NM_API int32_t nm_agent_psanimate_effective_weights(const NmAgent*, float* out, int32_t joint_capacity);
/* Read-only native contact/posture eligibility; 8 outputs, no recovery timer. */
NM_API int32_t nm_agent_support_status(const NmAgent *agent, float *out, int32_t length);

#ifdef __cplusplus
}
#endif
#endif
