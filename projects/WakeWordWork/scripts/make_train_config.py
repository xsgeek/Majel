import json, yaml
CONFIG = json.load(open('config.json'))
config = {}
config['window_step_ms'] = 10
config['train_dir'] = "trained_models/" + CONFIG['WAKE_WORD_NAME']
config['features'] = [
    {'features_dir': 'generated_augmented_features', 'sampling_weight': 2.0, 'penalty_weight': 1.0, 'truth': True, 'truncation_strategy': 'truncate_start', 'type': 'mmap'},
    {'features_dir': 'negative_datasets/speech', 'sampling_weight': 10.0, 'penalty_weight': 1.0, 'truth': False, 'truncation_strategy': 'random', 'type': 'mmap'},
    {'features_dir': 'negative_datasets/dinner_party', 'sampling_weight': 10.0, 'penalty_weight': 1.0, 'truth': False, 'truncation_strategy': 'random', 'type': 'mmap'},
    {'features_dir': 'negative_datasets/no_speech', 'sampling_weight': 5.0, 'penalty_weight': 1.0, 'truth': False, 'truncation_strategy': 'random', 'type': 'mmap'},
]
if CONFIG.get('USE_DINNER_PARTY_EVAL'):
    config['features'].append({'features_dir': 'negative_datasets/dinner_party_eval', 'sampling_weight': 1.0, 'penalty_weight': 1.0, 'truth': False, 'truncation_strategy': 'split', 'type': 'mmap'})
config['training_steps'] = [CONFIG['TRAINING_STEPS']]
config['positive_class_weight'] = [1]
config['negative_class_weight'] = [CONFIG['NEGATIVE_CLASS_WEIGHT']]
config['learning_rates'] = [0.001]
config['batch_size'] = 128
config['time_mask_max_size'] = [0]
config['time_mask_count'] = [0]
config['freq_mask_max_size'] = [0]
config['freq_mask_count'] = [0]
config['eval_step_interval'] = CONFIG['EVAL_STEP_INTERVAL']
config['clip_duration_ms'] = CONFIG['CLIP_DURATION_MS']
config['target_minimization'] = 0.9
config['minimization_metric'] = None
config['maximization_metric'] = 'average_viable_recall'
with open('training_parameters.yaml', 'w') as f:
    yaml.dump(config, f)
print('training_parameters.yaml written for', CONFIG['WAKE_WORD_NAME'])
