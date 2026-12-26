# Ant Pontoon Bridging experiment analysis & agent-based model

This repository contains all code used in the paper aside from the occupancy chain model: code for experiment video processing, data analysis, the agent-based model, and the growth process model.

## Reproducing paper figures & statistics

The raw ant experiment videos are large and take a long time to process. The agent-based model parameter sweep also takes a long time to run. We therefore provide the processed experiment video data and the agent-based model simulation data. 

The data folder can be found at [10.5281/zenodo.25662370](https://doi.org/10.5281/zenodo.25662370). This folder must be downloaded, unzipped, and placed into the root directory of this project.

Once the data folder is placed into the project, run `gen_figs.m` and `all_stats.m` to generate the figures and statistics used in the paper. Figure S8 is generated from the agent-based model data and is therefore run in the python model at `model/agent_based_model.ipynb`

## Reproducing all data & analysis

To reproduce all data, remove the "data" folder from the previous section if it is in the root directory of this project. Download the raw experiment videos, which can be found at (LINK), and place the folder into the root directory of this project.

First, run `ProcessAllVideoFiles.m` (obtains data from raw experiment videos), then `expanalysis.m` (obtains metrics like bridge length over time from analyzed video data), then `export_NT_files.m` (exports the dish coverage over time data used for the agent-based model). All agent-based model simulations can then be run by running all cells in `model/agent_based_model.ipynb`.

The data for the Kolmogorov-Smirnov test of whether the bridge angle relative to home location angle is uniform must also be re-done. This is completed by taking screenshots of the completed bridges, placing them into `data/bridge_screenshots/underfill_bridges/`, `data/bridge_screenshots/overfill_bridges/`, and `data/bridge_screenshots/overfill_long_bridges/` (for the two 4+ hr overfill runs), and running `collect_bridge_points.m`.

After this code is run, the paper figures and statistics are generated using `gen_figs.m` and `all_stats.m`.

## Simulation parameters derived from experiment data
The $N(t)$ curve is the average dish coverage fraction over all videos of a given type, obtained by running `export_NT_files.m`. $P_B(d)$ and $P_L(d)$ curves, and average ant length and speed, are obtained from `external_data/individual_join_tracking.csv`, which records the results of the manual ant tracking. The average angular speed and center of mass of ant rafts are obtained by running `raft_tracking.m`. The size of the dish and food island were obtained from their manufacturing specifications.