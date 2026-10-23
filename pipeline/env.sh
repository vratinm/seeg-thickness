# Lab RAVE environment on Quest. Use:  source /projects/p32942/rave/env.sh
module purge
module load R/4.5.1 gcc/12.4.0-gcc-8.5.0 binutils/2.43.1-gcc-8.5.0 lz4/1.10.0-gcc-8.5.0 zstd/1.5.6-gcc-8.5.0 hdf5/1.14.5-gcc-12.4.0 fftw/3.3.10-gcc-12.3.0 pandoc/2.14.0.3-gcc nodejs/18.13.0 cmake/3.30.5-gcc-8.5.0 2>/dev/null
export RAVE_ROOT=/projects/p32942/rave
export R_LIBS_USER=$RAVE_ROOT/R-4.5
export MAKEFLAGS="-j${SLURM_CPUS_PER_TASK:-4}"
umask 002
# link-time paths for lz4/zstd (their pkg-config files point elsewhere)
for d in $(echo "$LD_LIBRARY_PATH" | tr ":" "\n" | grep -E "/(lz4|zstd)-"); do export LIBRARY_PATH="$d${LIBRARY_PATH:+:$LIBRARY_PATH}"; export CPATH="${d%/lib*}/include${CPATH:+:$CPATH}"; done
