import { createClient } from "@/lib/supabase/server";
import { createAdminClient } from "@/lib/supabase/admin";
import { NextResponse } from "next/server";

export async function GET() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const adminClient = createAdminClient();
  const { data } = await adminClient
    .from("system_settings")
    .select("value")
    .eq("key", "ai_moderation")
    .single();

  const defaultSettings = { enabled: true, auto_enforce: false, report_threshold: 3 };
  const settings = { ...defaultSettings, ...(data?.value || {}) };
  return NextResponse.json(settings);
}

export async function POST(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Chưa đăng nhập" }, { status: 401 });

  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user.id).single();
  if (profile?.role !== "admin") return NextResponse.json({ error: "Không có quyền" }, { status: 403 });

  const body = await request.json();
  const { enabled, auto_enforce, report_threshold } = body;

  const adminClient = createAdminClient();
  const newSettingValue = {
    enabled: Boolean(enabled),
    auto_enforce: Boolean(auto_enforce),
    report_threshold: Math.max(1, parseInt(report_threshold || "3", 10)),
  };

  const { error } = await adminClient.from("system_settings").upsert({
    key: "ai_moderation",
    value: newSettingValue,
    updated_at: new Date().toISOString(),
    updated_by: user.id,
  });

  if (error) {
    return NextResponse.json({ error: error.message }, { status: 500 });
  }

  return NextResponse.json(newSettingValue);
}
