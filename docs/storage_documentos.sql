-- Bucket e políticas de acesso dos documentos do instrutor (Supabase Storage).
-- Copiado da migração do servidor (supabase/migrations/20261013120600_storage.sql).
-- Só o trecho usado por este app; o bucket de avatares e o resto do schema ficam no repositório do sistema.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('instructor-documents', 'instructor-documents', false, 5242880,
    array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do nothing;

-- Comprovantes do instrutor: privados (dono e admins).
create policy "documentos: dono lê"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'instructor-documents' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "documentos: admin lê"
  on storage.objects for select
  to authenticated
  using (bucket_id = 'instructor-documents' and (select public.is_admin()));

create policy "documentos: dono envia"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'instructor-documents' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "documentos: dono atualiza"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'instructor-documents' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "documentos: dono remove"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'instructor-documents' and (storage.foldername(name))[1] = (select auth.uid())::text);
