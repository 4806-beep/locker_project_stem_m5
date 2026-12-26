-- SmartDoorLock Cardless-ATM Single-Use Unlock PIN Migration
-- Run in Supabase Dashboard -> SQL Editor

alter table public.locker_otps
  add column if not exists expires_at timestamptz null;

alter table public.locker_commands
  drop constraint if exists locker_commands_command_type_check;

alter table public.locker_commands
  add constraint locker_commands_command_type_check
  check (
    command_type in (
      'UNLOCK',
      'UNLOCK_ALL',
      'CLEAR_LOCKOUT',
      'SERVO_TEST',
      'SERVO_STOP',
      'SET_OTP'
    )
  );

alter table public.locker_events
  drop constraint if exists locker_events_event_type_check;

alter table public.locker_events
  add constraint locker_events_event_type_check
  check (
    event_type in (
      'OTP_CREATED',
      'OTP_EXPIRED',
      'LOCKER_STATE',
      'TAMPER_ALERT',
      'LOCKOUT_ALERT',
      'HEARTBEAT',
      'COMMAND_ACK'
    )
  );
