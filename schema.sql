-- 1. Profiles Table (includes Co-op presence columns)
create table if not exists profiles (
  id uuid references auth.users on delete cascade primary key,
  username text default 'Adventurer',
  coins int default 250,
  last_check_in_at timestamp with time zone,
  last_check_in_mood text,
  daily_xp_earned int default 0,
  daily_coins_earned int default 0,
  recovery_streak int default 0,
  rest_day_active boolean default false,
  real_world_rewards text[] default array['Watch 1 episode', 'Iced matcha break'],
  pet_species text default 'capybud',
  pet_stage int default 0,
  has_unlocked_pet_choice boolean not null default false,
  is_pet_alive boolean not null default true,
  owned_pet_species text[] not null default '{}',
  discovered_pet_species text[] not null default '{}',
  pet_memorials jsonb not null default '[]'::jsonb,
  pet_memorialized boolean not null default false,
  is_online boolean default false,
  is_focusing boolean default false,
  current_room text default 'Sunny meadow',
  updated_at timestamp with time zone default timezone('utc'::text, now())
);

alter table profiles
  add column if not exists last_check_in_at timestamp with time zone,
  add column if not exists last_check_in_mood text,
  add column if not exists has_unlocked_pet_choice boolean not null default false,
  add column if not exists is_pet_alive boolean not null default true,
  add column if not exists owned_pet_species text[] not null default '{}',
  add column if not exists discovered_pet_species text[] not null default '{}',
  add column if not exists pet_memorials jsonb not null default '[]'::jsonb,
  add column if not exists pet_memorialized boolean not null default false;

-- 2. Pets Table
create table if not exists pets (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references profiles(id) on delete cascade unique not null,
  name text not null default 'Capybud',
  species text not null default 'capybud',
  personality text not null default 'Cozy Companion',
  level int default 1,
  xp int default 0,
  hp int default 100,
  bond int default 30,
  health_state text default 'Healthy',
  mood_state text default 'Happy',
  stage int default 0,
  equipped_bg text default 'Sunny Meadow'
);

-- 3. Quests Table
create table if not exists quests (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references profiles(id) on delete cascade not null,
  title text not null,
  difficulty text not null check (difficulty in ('Easy', 'Medium', 'Hard')),
  status text not null default 'active' check (status in ('active', 'completed', 'overdue')),
  pomodoro_verified boolean default false,
  real_world_reward text,
  created_at timestamp with time zone default timezone('utc'::text, now())
);

-- 4. Inventory Table
create table if not exists inventory (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references profiles(id) on delete cascade not null,
  item_key text not null,
  item_type text not null,
  quantity int default 1,
  unique(user_id, item_key)
);

-- 5. Growth Journal Table
create table if not exists journal_entries (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references profiles(id) on delete cascade not null,
  quest_title text not null,
  reflection text default '',
  emoji_badge text default '🌱',
  created_at timestamp with time zone default timezone('utc'::text, now())
);

-- 6. Co-op Room Messages Table
create table if not exists room_messages (
  id uuid default gen_random_uuid() primary key,
  room_name text not null,
  sender_id uuid references profiles(id) on delete set null,
  sender_name text not null,
  message text not null,
  created_at timestamp with time zone default timezone('utc'::text, now())
);

-- 7. Security Rules (Required so Flutter can save & read data)
alter table profiles enable row level security;
alter table pets enable row level security;
alter table quests enable row level security;
alter table inventory enable row level security;
alter table journal_entries enable row level security;
alter table room_messages enable row level security;

create policy "Users can view all profiles for Co-op" on profiles for select using (true);
create policy "Users manage own profile" on profiles for all using (auth.uid() = id);
create policy "Users manage own pet" on pets for all using (auth.uid() = user_id);
create policy "Users manage own quests" on quests for all using (auth.uid() = user_id);
create policy "Users manage own inventory" on inventory for all using (auth.uid() = user_id);
create policy "Users manage own journal" on journal_entries for all using (auth.uid() = user_id);
create policy "Anyone can read/send Co-op messages" on room_messages for all using (true);