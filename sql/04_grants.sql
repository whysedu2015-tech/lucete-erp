begin;
grant select, insert, update, delete on
  public.student_classes, public.attendance, public.makeup_lessons,
  public.counseling_notes, public.tuition_payments,
  public.academy_settings, public.kiosk_devices
to authenticated;
commit;
