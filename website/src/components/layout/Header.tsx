"use client";

import { useState } from "react";
import Link from "next/link";
import { Bell, Menu, Search, User, ChevronDown, LogOut, Settings } from "lucide-react";
import type { UserRole } from "@/types/database";
import { formatRoleName } from "@/lib/utils/format";
import { logoutAction } from "@/app/actions/auth";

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
  const [showDropdown, setShowDropdown] = useState(false);
  const [showMobileMenu, setShowMobileMenu] = useState(false);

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
        onClick={() => setShowMobileMenu(!showMobileMenu)}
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
        <Link
          href="/overview"
          className="relative p-2 rounded-lg hover:bg-gray-100 transition-colors"
        >
          <Bell className="w-5 h-5 text-gray-600" />
          {/* Badge số thông báo */}
          <span className="absolute -top-0.5 -right-0.5 w-4 h-4 rounded-full bg-red-500 text-white text-[10px] flex items-center justify-center font-bold">
            3
          </span>
        </Link>

        {/* User dropdown */}
        <div className="relative">
          <button
            onClick={() => setShowDropdown(!showDropdown)}
            className="flex items-center gap-2 p-1.5 pr-3 rounded-lg hover:bg-gray-100 transition-colors"
          >
            {/* Avatar */}
            <div className="w-8 h-8 rounded-full flex items-center justify-center text-white text-sm font-bold"
              style={{ background: "linear-gradient(135deg, #6366f1, #818cf8)" }}>
              {fullName?.charAt(0)?.toUpperCase() || username?.charAt(0)?.toUpperCase() || "U"}
            </div>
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
                  <p className="text-xs text-gray-500 truncate">{role}</p>
                </div>
                <div className="py-1">
                  <Link href="/settings" onClick={() => setShowDropdown(false)}
                    className="flex items-center gap-2 px-3 py-2 text-sm text-gray-700 hover:bg-gray-50 transition-colors">
                    <Settings className="w-4 h-4" />
                    Cài đặt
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
