"use client";

import { useState, useEffect } from "react";
import Link from "next/link";
import { Bell, Menu, Search, User, ChevronDown, LogOut, Settings, Check } from "lucide-react";
import type { UserRole } from "@/types/database";
import { formatRoleName } from "@/lib/utils/format";
import { logoutAction } from "@/app/actions/auth";
import { createClient } from "@/lib/supabase/client";
import { formatDateTime } from "@/lib/utils/format";

interface HeaderProps {
  role: UserRole;
  username?: string | null;
  fullName?: string | null;
  avatarUrl?: string | null;
}

/**
 * Header bar — hiển thị thông tin user, notifications, search.
 */
export default function Header({ role, username, fullName, avatarUrl }: HeaderProps) {
  const supabase = createClient();
  const [showDropdown, setShowDropdown] = useState(false);
  const [showMobileMenu, setShowMobileMenu] = useState(false);
  const [showNotifications, setShowNotifications] = useState(false);
  
  const [notifications, setNotifications] = useState<any[]>([]);
  const [unreadCount, setUnreadCount] = useState(0);

  // Fetch notifications
  useEffect(() => {
    async function fetchNotifications() {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;
      
      const { data } = await supabase
        .from("notifications")
        .select("*")
        .eq("user_id", user.id)
        .order("created_at", { ascending: false })
        .limit(10);
        
      if (data) {
        setNotifications(data);
        setUnreadCount(data.filter((n: any) => !n.is_read).length);
      }
    }
    
    fetchNotifications();
    
    // Setup real-time subscription (Optional, but good for UX)
    const channel = supabase.channel('custom-all-channel')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'notifications' }, () => {
        fetchNotifications();
      })
      .subscribe();
      
    return () => {
      supabase.removeChannel(channel);
    };
  }, []);

  async function markAllAsRead() {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;
    
    await supabase.from("notifications").update({ is_read: true }).eq("user_id", user.id).eq("is_read", false);
    setUnreadCount(0);
    setNotifications(notifications.map(n => ({ ...n, is_read: true })));
  }

  // Màu badge theo role
  const roleBadgeColors: Record<string, string> = {
    admin: "bg-red-100 text-red-700",
    content_creator: "bg-blue-100 text-blue-700",
    content_reviewer: "bg-green-100 text-green-700",
    user: "bg-gray-100 text-gray-700",
  };

  return (
    <header className="sticky top-0 z-30 flex items-center justify-between h-16 px-4 lg:px-6 border-b"
      style={{ background: "var(--card)", borderColor: "var(--border)" }}>
      {/* Mobile menu toggle */}
      <button
        className="lg:hidden p-2 rounded-lg hover:bg-gray-100 transition-colors"
        onClick={() => window.dispatchEvent(new CustomEvent('toggle-mobile-sidebar'))}
      >
        <Menu className="w-5 h-5 text-gray-600" />
      </button>

      {/* Search (desktop) */}
      <div className="hidden md:flex items-center gap-2 flex-1 max-w-md">
        <div className="relative w-full">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input
            type="text"
            placeholder="Tìm kiếm..."
            className="w-full pl-10 pr-4 py-2 text-sm rounded-lg border bg-gray-50 text-gray-900
              focus:outline-none focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
            style={{ borderColor: "var(--border)" }}
          />
        </div>
      </div>

      {/* Right section */}
      <div className="flex items-center gap-3">
        {/* Notifications */}
        <div className="relative">
          <button
            onClick={() => { setShowNotifications(!showNotifications); setShowDropdown(false); }}
            className="relative p-2 rounded-lg hover:bg-gray-100 transition-colors"
          >
            <Bell className="w-5 h-5 text-gray-600" />
            {/* Badge số thông báo */}
            {unreadCount > 0 && (
              <span className="absolute -top-0.5 -right-0.5 min-w-4 h-4 px-1 rounded-full bg-red-500 text-white text-[10px] flex items-center justify-center font-bold">
                {unreadCount > 9 ? "9+" : unreadCount}
              </span>
            )}
          </button>
          
          {/* Notifications Dropdown */}
          {showNotifications && (
            <>
              <div className="fixed inset-0 z-40 bg-black/20 sm:bg-transparent backdrop-blur-[2px] sm:backdrop-blur-none" onClick={() => setShowNotifications(false)} />
              <div className="fixed sm:absolute left-3 right-3 sm:left-auto sm:right-0 top-16 sm:top-auto sm:mt-2 sm:w-85 rounded-2xl border bg-white z-50 animate-scale-in flex flex-col shadow-2xl overflow-hidden"
                style={{ borderColor: "var(--border)", maxHeight: '80vh' }}>
                <div className="p-3.5 border-b flex justify-between items-center bg-gray-50/50" style={{ borderColor: "var(--border)" }}>
                  <p className="text-sm font-bold text-gray-900 flex items-center gap-2">
                    <Bell className="w-4 h-4 text-indigo-600" /> Thông báo
                  </p>
                  {unreadCount > 0 && (
                    <button onClick={markAllAsRead} className="text-xs text-indigo-600 font-bold hover:underline flex items-center gap-1">
                      <Check className="w-3.5 h-3.5" /> Đánh dấu đã đọc
                    </button>
                  )}
                </div>
                <div className="overflow-y-auto flex-1">
                  {notifications.length === 0 ? (
                    <div className="p-6 text-center text-gray-500 text-sm">
                      <Bell className="w-8 h-8 text-gray-300 mx-auto mb-2" />
                      Không có thông báo nào
                    </div>
                  ) : (
                    <div className="divide-y divide-gray-50">
                      {notifications.map(notification => (
                        <div key={notification.id} className={`p-3 hover:bg-gray-50 transition-colors ${!notification.is_read ? 'bg-indigo-50/30' : ''}`}>
                          <p className={`text-sm ${!notification.is_read ? 'font-bold text-gray-900' : 'font-medium text-gray-700'}`}>{notification.title}</p>
                          {notification.body && <p className="text-xs text-gray-500 mt-0.5 line-clamp-2">{notification.body}</p>}
                          <p className="text-[10px] text-gray-400 mt-1">{formatDateTime(notification.created_at)}</p>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            </>
          )}
        </div>

        {/* User dropdown */}
        <div className="relative">
          <button
            onClick={() => { setShowDropdown(!showDropdown); setShowNotifications(false); }}
            className="flex items-center gap-2 p-1.5 pr-3 rounded-lg hover:bg-gray-100 transition-colors"
          >
            {/* Avatar */}
            {avatarUrl ? (
              <img src={avatarUrl} alt="Avatar" className="w-8 h-8 rounded-full object-cover border border-gray-200" />
            ) : (
              <div className="w-8 h-8 rounded-full flex items-center justify-center text-white text-sm font-bold"
                style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}>
                {fullName?.charAt(0)?.toUpperCase() || username?.charAt(0)?.toUpperCase() || "U"}
              </div>
            )}
            
            <div className="hidden sm:block text-left">
              <p className="text-sm font-medium text-gray-900 leading-none">
                {fullName || username || "User"}
              </p>
              <span className={`inline-block mt-0.5 text-[10px] font-semibold px-1.5 py-0.5 rounded-full ${roleBadgeColors[role]}`}>
                {formatRoleName(role)}
              </span>
            </div>
            <ChevronDown className="w-4 h-4 text-gray-400 hidden sm:block" />
          </button>

          {/* Dropdown menu */}
          {showDropdown && (
            <>
              <div className="fixed inset-0 z-40" onClick={() => setShowDropdown(false)} />
              <div className="absolute right-0 mt-2 w-56 rounded-xl border bg-white z-50 animate-scale-in"
                style={{ borderColor: "var(--border)", boxShadow: "var(--shadow-lg)" }}>
                <div className="p-3 border-b" style={{ borderColor: "var(--border)" }}>
                  <p className="text-sm font-medium text-gray-900">{fullName || username}</p>
                  <p className="text-xs text-gray-500 truncate">{formatRoleName(role)}</p>
                </div>
                <div className="py-1">
                  <Link href="/settings" onClick={() => setShowDropdown(false)}
                    className="flex items-center gap-2 px-3 py-2 text-sm text-gray-700 hover:bg-gray-50 transition-colors">
                    <Settings className="w-4 h-4" />
                    Cài đặt tài khoản
                  </Link>
                  <form action={logoutAction}>
                    <button type="submit"
                      className="flex items-center gap-2 w-full px-3 py-2 text-sm text-red-600 hover:bg-red-50 transition-colors">
                      <LogOut className="w-4 h-4" />
                      Đăng xuất
                    </button>
                  </form>
                </div>
              </div>
            </>
          )}
        </div>
      </div>
    </header>
  );
}
