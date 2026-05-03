"use client";

import { useState } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  BookOpen,
  ChevronLeft,
  ChevronRight,
  LogOut,
} from "lucide-react";
import { getNavigationByRole, type NavGroup } from "@/constants/navigation";
import type { UserRole } from "@/types/database";
import { logoutAction } from "@/app/actions/auth";

interface SidebarProps {
  role: UserRole;
  username?: string | null;
  avatarUrl?: string | null;
}

/**
 * Sidebar navigation — responsive, collapsible.
 * Menu items thay đổi theo role người dùng.
 */
export default function Sidebar({ role, username, avatarUrl }: SidebarProps) {
  const [collapsed, setCollapsed] = useState(false);
  const pathname = usePathname();
  const navGroups: NavGroup[] = getNavigationByRole(role);

  return (
    <>
      {/* Sidebar desktop */}
      <aside
        className={`hidden lg:flex flex-col fixed top-0 left-0 h-screen z-40 transition-all duration-300 ${
          collapsed ? "w-[72px]" : "w-64"
        }`}
        style={{ background: "var(--sidebar-bg)" }}
      >
        {/* Logo / Channel Info */}
        {role === "content_creator" ? (
          <div className={`flex flex-col items-center justify-center py-6 border-b border-white/10 flex-shrink-0 transition-all ${collapsed ? "px-2" : "px-4"}`}>
            <div className={`rounded-full bg-indigo-500 flex items-center justify-center text-white font-bold overflow-hidden mb-3 ${collapsed ? "w-10 h-10 text-sm" : "w-24 h-24 text-3xl"} shadow-lg border-2 border-white/20 transition-all`}>
              {avatarUrl ? (
                <img src={avatarUrl} alt="Avatar" className="w-full h-full object-cover" />
              ) : (
                username ? username.charAt(0).toUpperCase() : "C"
              )}
            </div>
            {!collapsed && (
              <div className="text-center animate-fade-in w-full px-2">
                <p className="text-white font-bold text-base tracking-tight mb-0.5 truncate">Kênh của bạn</p>
                <p className="text-indigo-200 text-xs font-medium truncate">@{username || "creator"}</p>
              </div>
            )}
          </div>
        ) : (
          <div className="flex items-center gap-3 px-4 h-16 border-b border-white/10 flex-shrink-0">
            <div
              className="flex items-center justify-center w-9 h-9 rounded-lg flex-shrink-0"
              style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}
            >
              <BookOpen className="w-5 h-5 text-white" />
            </div>
            {!collapsed && (
              <span className="text-white font-bold text-lg tracking-tight">
                ALS Admin
              </span>
            )}
          </div>
        )}

        {/* Navigation */}
        <nav className="flex-1 overflow-y-auto py-4 px-3 space-y-6">
          {navGroups.map((group, index) => (
            <div key={group.title} className={role === "content_creator" && index > 0 ? "pt-4 border-t border-white/10" : ""}>
              {!collapsed && role !== "content_creator" && (
                <p className="text-xs font-semibold uppercase tracking-wider mb-2 px-3"
                  style={{ color: "var(--muted-light)" }}>
                  {group.title}
                </p>
              )}
              <div className="space-y-1">
                {group.items.map((item) => {
                  const isActive = pathname === item.href || (item.href !== "/users" && item.href !== "/overview" && pathname.startsWith(item.href + "/"));
                  const Icon = item.icon;
                  return (
                    <Link
                      key={item.href}
                      href={item.href}
                      className={`flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${
                        isActive
                          ? "text-white"
                          : "hover:bg-white/5"
                      }`}
                      style={{
                        color: isActive ? "var(--sidebar-text-active)" : "var(--sidebar-text)",
                        background: isActive ? "var(--sidebar-active)" : undefined,
                      }}
                      title={collapsed ? item.label : undefined}
                    >
                      <Icon className="w-5 h-5 flex-shrink-0" />
                      {!collapsed && <span>{item.label}</span>}
                    </Link>
                  );
                })}
              </div>
            </div>
          ))}
        </nav>

        {/* Footer — Đăng xuất & Collapse toggle */}
        <div className="border-t border-white/10 p-3 space-y-2 flex-shrink-0">
          <form action={logoutAction}>
            <button
              type="submit"
              className="flex items-center gap-3 w-full px-3 py-2.5 rounded-lg text-sm font-medium transition-all hover:bg-white/5"
              style={{ color: "var(--sidebar-text)" }}
            >
              <LogOut className="w-5 h-5 flex-shrink-0" />
              {!collapsed && <span>Đăng xuất</span>}
            </button>
          </form>
          <button
            onClick={() => setCollapsed(!collapsed)}
            className="flex items-center justify-center w-full py-2 rounded-lg hover:bg-white/5 transition-all"
            style={{ color: "var(--sidebar-text)" }}
          >
            {collapsed ? <ChevronRight className="w-5 h-5" /> : <ChevronLeft className="w-5 h-5" />}
          </button>
        </div>
      </aside>

      {/* Mobile bottom nav — simplified */}
      <nav
        className="lg:hidden fixed bottom-0 left-0 right-0 z-40 border-t flex justify-around py-2 px-1"
        style={{ background: "var(--sidebar-bg)", borderColor: "rgba(255,255,255,0.1)" }}
      >
        {navGroups[0]?.items.concat(navGroups[1]?.items || []).slice(0, 5).map((item) => {
          const isActive = pathname === item.href || (item.href !== "/users" && item.href !== "/overview" && pathname.startsWith(item.href + "/"));
          const Icon = item.icon;
          return (
            <Link
              key={item.href}
              href={item.href}
              className="flex flex-col items-center gap-0.5 px-2 py-1 rounded-lg text-xs transition-all"
              style={{ color: isActive ? "#818cf8" : "var(--sidebar-text)" }}
            >
              <Icon className="w-5 h-5" />
              <span className="truncate max-w-[56px]">{item.label}</span>
            </Link>
          );
        })}
      </nav>
    </>
  );
}
