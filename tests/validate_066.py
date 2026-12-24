"""Static regression for actor teardown; not a Godot runtime test."""
from pathlib import Path
root = Path(__file__).resolve().parents[1]
s = (root/'scripts/studio.gd').read_text()
v = (root/'scripts/voxel_damage.gd').read_text()
def block(src,name):
    return src.split('func '+name+'(',1)[1].split('\nfunc ',1)[0]
remove=block(s,'_remove_homer')
assert 'voxel_damage.forget(' not in s
assert '_discard_actor_voxels(agents[selected]["nodes"])' in remove
assert remove.index('_discard_actor_voxels')<remove.index('runtime.remove(selected)')<remove.index('agents[selected]["root"].queue_free()')<remove.index('agents.erase(selected)')
cleanup=block(s,'_discard_actor_voxels')
assert 'is_instance_valid(voxel_damage)' in cleanup and 'cache is Dictionary' in cleanup and 'is_instance_valid(node)' in cleanup and 'cache.erase(node.get_instance_id())' in cleanup
assert 'node.tree_exiting.is_connected(cleanup)' in v and 'node.tree_exiting.connect(cleanup,CONNECT_ONE_SHOT)' in v
assert 'states.erase(key)' in block(v,'_forget_id')
assert 'is_instance_valid(node)' in block(v,'clear')
assert '_remove_homer()' in block(s,'_switch_mode')
print('PASS: actor removal does not call missing forget(); cache erased before native teardown; tree-exit cleanup and repair guards; mode switching retains actor teardown.')
