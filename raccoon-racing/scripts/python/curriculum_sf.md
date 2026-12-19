# Training Commands Reference

## 1. Editor Test (Local Debugging / CPU)
Quick run configuration with a single worker, visualization enabled, and small batch size for local testing.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=editor_test \
        --experiment_dir=logs/sf \
        --restart_behavior=overwrite \
        --device=cpu \
        --speedup=1 \
        --num_workers=1 \
        --num_envs_per_worker=1 \
        --worker_num_splits=1 \
        --serial_mode=True \
        --async_rl=False \
        --learning_rate=0.0003 \
        --gamma=0.99 \
        --batch_size=256 \
        --num_epochs=1 \
        --rollout=32 \
        --train_for_env_steps=50000 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --viz \
        --training_mode=curriculum
```

---

## 2. Full Scale Training -- curriculum
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/curriculum \
        --speedup=1 \
        --learning_rate=0.00005 \
        --exploration_loss_coeff=0.02 \
        --gamma=0.995 \
        --batch_size=2048 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=10 \
        --training_mode=curriculum \
        --train_for_env_steps=10_500_000
```

---

## 3. Full Scale Training -- early
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/early \
        --speedup=1 \
        --device=cpu \
        --learning_rate=0.00003 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=0.0005 \
        --exploration_loss_coeff=0.02 \
        --gamma=0.995 \
        --batch_size=2048 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=4 \
        --training_mode=early \
        --train_for_env_steps=30_000_000
```

---

## 4. Full Scale Training -- mid
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/mid \
        --speedup=1 \
        --device=cpu \
        --learning_rate=0.00003 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=0.0001 \
        --exploration_loss_coeff=0.01 \
        --gamma=0.995 \
        --batch_size=2048 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=4 \
        --training_mode=mid \
        --train_for_env_steps=40_000_000
```

---

---

## 5.1 Full Scale Training -- proppy
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/proppy \
        --speedup=1 \
        --device=cpu \
        --learning_rate=0.00003 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=2e-4 \
        --exploration_loss_coeff=0.01 \
        --gamma=0.995 \
        --batch_size=2048 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=4 \
        --training_mode=proppy \
        --train_for_env_steps=50_000_000
```

---

## 5.2 Full Scale Training -- proppy
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/proppy \
        --speedup=1 \
        --device=cpu \
        --learning_rate=0.00003 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=0.00005 \
        --exploration_loss_coeff=0.002 \
        --gamma=0.995 \
        --batch_size=2048 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=4 \
        --training_mode=proppy \
        --train_for_env_steps=90_000_000
```

---

## 6. Full Scale Training -- competitive
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/competitive \
        --speedup=1 \
        --device=cpu \
        --learning_rate=1e-4 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=1e-4 \
        --exploration_loss_coeff=0.0001 \
        --gamma=0.995 \
        --batch_size=8192 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=3 \
        --training_mode=competitive \
        --train_for_env_steps=300_000_000
```


## 7. Transition to adversarial
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/transition \
        --speedup=1 \
        --device=cpu \
        --learning_rate=1e-4 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=3e-4 \
        --exploration_loss_coeff=0.005 \
        --gamma=0.995 \
        --batch_size=8192 \
        --num_epochs=3 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=5 \
        --training_mode=transition \
        --godot_disruptors=2 \
        --train_for_env_steps=325_000_000
```


## 7. Full adversarial
Production/general training setup using multiple workers, RNN memory, and larger step limits.

```bash
python curriculum_sf.py \
        --env=gdrl \
        --env_path=/mnt/dump/dump-projects/Godot/RaccoonRacing/github-data/misc/tmp/rl-training.x86_64 \
        --experiment_name=RaccoonRacing \
        --train_dir=train/adversarial \
        --speedup=1 \
        --device=cpu \
        --learning_rate=1e-4 \
        --lr_schedule=kl_adaptive_minibatch \
        --lr_adaptive_min=0.000001 \
        --lr_adaptive_max=2e-4 \
        --exploration_loss_coeff=0.0025 \
        --gamma=0.995 \
        --batch_size=8192 \
        --num_epochs=2 \
        --rollout=64 \
        --encoder_mlp_layers 256 256 \
        --nonlinearity=relu \
        --worker_num_splits=1 \
        --serial_mode=False \
        --async_rl=True \
        --restart_behavior=resume \
        --use_rnn=True \
        --rnn_type=lstm \
        --rnn_size=128 \
        --recurrence=64 \
        --decoder_mlp_layers 128 \
        --num_workers=16 \
        --num_envs_per_worker=1 \
        --viz \
        --env_speedup=4 \
        --training_mode=adversarial \
        --godot_disruptors=1 \
        --train_for_env_steps=450_000_000
```
