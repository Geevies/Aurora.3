/// Called on [/mob/living/Initialize(mapload)], for the mob to register to relevant signals.
/mob/living/proc/register_init_signals()
	RegisterSignal(src, COMSIG_LIVING_SET_BUCKLED, PROC_REF(on_buckle_changed))
	RegisterSignals(src, list(SIGNAL_ADDTRAIT(TRAIT_UNDENSE), SIGNAL_REMOVETRAIT(TRAIT_UNDENSE)), PROC_REF(undense_changed))

/// Buckling and release both change whether the turf can raise this mob.
/mob/living/proc/on_buckle_changed()
	SIGNAL_HANDLER
	update_surface_elevation()

/// Called when [TRAIT_UNDENSE] is gained or lost
/mob/living/proc/undense_changed(datum/source)
	SIGNAL_HANDLER
	update_density()
