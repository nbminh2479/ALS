import { createClient } from "@supabase/supabase-js";

/**
 * Supabase client với Service Role Key cho các thao tác admin.
 * CHỈ sử dụng trên server (Server Components, Route Handlers, Server Actions).
 * Client này bypass RLS — dùng cẩn thận.
 */
export function createAdminClient() {
  return createClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.SUPABASE_SERVICE_ROLE_KEY!,
    {
      auth: {
        autoRefreshToken: false,
        persistSession: false,
      },
    }
  );
}
