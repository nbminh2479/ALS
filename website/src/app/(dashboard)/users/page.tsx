"use client";

import { useState, useEffect, useCallback } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Search, UserPlus, Shield, Ban, MoreVertical, ChevronLeft, ChevronRight, Key } from "lucide-react";
import { formatRoleName, formatDateTime } from "@/lib/utils/format";
import { useToast } from "@/components/ui/Toast";

/**
 * Trang quản lý người dùng (Admin only)
 * - Danh sách users với search, filter
 * - Tạo tài khoản, đổi role, vô hiệu hóa
 */
export default function UsersPage() {
  const router = useRouter();
  const supabase = createClient();
  const { showToast } = useToast();
  const [users, setUsers] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState("");
  const [roleFilter, setRoleFilter] = useState("");
  const [page, setPage] = useState(0);
  const [total, setTotal] = useState(0);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [actionMenu, setActionMenu] = useState<string | null>(null);
  const pageSize = 10;

  // Lấy danh sách users
  const fetchUsers = useCallback(async () => {
    setLoading(true);
    try {
      let query = supabase
        .from("profiles")
        .select("*", { count: "exact" })
        .order("updated_at", { ascending: false })
        .range(page * pageSize, (page + 1) * pageSize - 1);

      if (search) {
        query = query.or(`username.ilike.%${search}%,full_name.ilike.%${search}%`);
      }
      if (roleFilter) {
        query = query.eq("role", roleFilter);
      }

      const { data, count, error } = await query;
      if (error) {
        console.error("[UsersPage] Error fetching users:", error);
        showToast("error", "Lỗi khi tải danh sách người dùng: " + error.message);
      } else {
        setUsers(data || []);
        setTotal(count || 0);
      }
    } catch (err: any) {
      console.error("[UsersPage] Exception during fetchUsers:", err);
      showToast("error", "Lỗi kết nối tới máy chủ");
    } finally {
      setLoading(false);
    }
  }, [page, search, roleFilter, showToast]);

  useEffect(() => { fetchUsers(); }, [fetchUsers]);

  // Đổi role user
  async function changeRole(userId: string, newRole: string) {
    const { error } = await supabase
      .from("profiles")
      .update({ role: newRole })
      .eq("id", userId);
    if (error) {
      showToast("error", "Lỗi: " + error.message);
    } else {
      showToast("success", "Đã cập nhật vai trò");
      fetchUsers();
    }
    setActionMenu(null);
  }

  // Cấp lại mật khẩu
  async function resetPassword(userId: string) {
    if (!confirm("Bạn có chắc chắn muốn cấp lại mật khẩu cho user này?")) return;
    
    setLoading(true);
    try {
      const res = await fetch("/api/admin/reset-password", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ userId }),
      });
      const data = await res.json();
      if (data.error) {
        showToast("error", "Lỗi: " + data.error);
      } else {
        alert(`Mật khẩu mới của user là:\n\n${data.newPassword}\n\nHãy copy và gửi cho người dùng.`);
      }
    } catch (err: any) {
      showToast("error", "Lỗi hệ thống");
    } finally {
      setLoading(false);
      setActionMenu(null);
    }
  }

  // Vô hiệu hóa / kích hoạt tài khoản
  async function toggleActive(userId: string, isActive: boolean) {
    const { error } = await supabase
      .from("profiles")
      .update({ is_active: !isActive })
      .eq("id", userId);
    if (error) {
      showToast("error", "Lỗi: " + error.message);
    } else {
      showToast("success", isActive ? "Đã vô hiệu hóa tài khoản" : "Đã kích hoạt tài khoản");
      fetchUsers();
    }
    setActionMenu(null);
  }

  // Tạo tài khoản mới
  async function handleCreateUser(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const formData = new FormData(e.currentTarget);
    const res = await fetch("/api/admin/users", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        email: formData.get("email"),
        password: formData.get("password"),
        username: formData.get("username"),
        fullName: formData.get("fullName"),
        role: formData.get("role"),
      }),
    });
    const data = await res.json();
    if (data.error) {
      showToast("error", data.error);
    } else {
      showToast("success", "Đã tạo tài khoản thành công");
      setShowCreateModal(false);
      fetchUsers();
    }
  }

  const totalPages = Math.ceil(total / pageSize);
  const roleBadge: Record<string, string> = {
    admin: "bg-red-100 text-red-700", content_creator: "bg-blue-100 text-blue-700",
    content_reviewer: "bg-green-100 text-green-700", user: "bg-gray-100 text-gray-600",
  };

  return (
    <div>
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-900">Quản lý người dùng</h1>
          <p className="text-sm text-gray-500 mt-1">Tổng cộng {total} người dùng</p>
        </div>
        <button onClick={() => setShowCreateModal(true)}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-white text-sm font-semibold transition-all"
          style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
          <UserPlus className="w-4 h-4" /> Tạo tài khoản
        </button>
      </div>

      {/* Filters */}
      <div className="flex flex-col sm:flex-row gap-3 mb-4">
        <div className="relative flex-1 max-w-sm">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
          <input type="text" placeholder="Tìm theo tên, username..." value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(0); }}
            className="w-full pl-10 pr-4 py-2.5 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500 transition-all"
            style={{ borderColor: "var(--border)" }} />
        </div>
        <select value={roleFilter} onChange={(e) => { setRoleFilter(e.target.value); setPage(0); }}
          className="px-4 py-2.5 text-sm rounded-xl border bg-white focus:outline-none focus:ring-2 focus:ring-indigo-500"
          style={{ borderColor: "var(--border)" }}>
          <option value="">Tất cả vai trò</option>
          <option value="user">Người dùng</option>
          <option value="admin">Admin</option>
          <option value="content_creator">Content Creator</option>
          <option value="content_reviewer">Content Reviewer</option>
        </select>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl border overflow-hidden" style={{ borderColor: "var(--border)" }}>
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b" style={{ borderColor: "var(--border)", background: "var(--border-light)" }}>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3">Người dùng</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3">Vai trò</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3 hidden md:table-cell">Trạng thái</th>
                <th className="text-left text-xs font-semibold text-gray-500 uppercase px-4 py-3 hidden lg:table-cell">Cập nhật</th>
                <th className="text-right text-xs font-semibold text-gray-500 uppercase px-4 py-3">Thao tác</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                Array.from({ length: 5 }).map((_, i) => (
                  <tr key={i} className="border-b" style={{ borderColor: "var(--border-light)" }}>
                    <td className="px-4 py-3"><div className="skeleton h-4 w-32" /></td>
                    <td className="px-4 py-3"><div className="skeleton h-4 w-20" /></td>
                    <td className="px-4 py-3 hidden md:table-cell"><div className="skeleton h-4 w-16" /></td>
                    <td className="px-4 py-3 hidden lg:table-cell"><div className="skeleton h-4 w-24" /></td>
                    <td className="px-4 py-3"><div className="skeleton h-4 w-8 ml-auto" /></td>
                  </tr>
                ))
              ) : users.map((u) => (
                <tr key={u.id} 
                  className="border-b hover:bg-gray-50 transition-colors cursor-pointer" 
                  style={{ borderColor: "var(--border-light)" }}
                  onClick={() => router.push(`/users/${u.id}`)}
                >
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-3">
                      <div className="w-9 h-9 rounded-full flex items-center justify-center text-white text-xs font-bold flex-shrink-0 overflow-hidden shadow-xs border border-gray-100 bg-indigo-500">
                        {u.avatar_url ? (
                          <img
                            src={u.avatar_url}
                            alt={u.full_name || u.username || "Avatar"}
                            className="w-full h-full object-cover"
                          />
                        ) : (
                          (u.full_name || u.username || "U").charAt(0).toUpperCase()
                        )}
                      </div>
                      <div className="min-w-0">
                        <p className="text-sm font-medium text-gray-900 truncate">{u.full_name || u.username || "—"}</p>
                        <p className="text-xs text-gray-400 truncate">@{u.username || "—"}</p>
                      </div>
                    </div>
                  </td>
                  <td className="px-4 py-3">
                    <span className={`text-xs font-semibold px-2 py-1 rounded-full ${roleBadge[u.role] || ""}`}>
                      {formatRoleName(u.role)}
                    </span>
                  </td>
                  <td className="px-4 py-3 hidden md:table-cell">
                    <span className={`text-xs font-semibold px-2 py-1 rounded-full ${u.is_active ? "bg-green-100 text-green-700" : "bg-red-100 text-red-700"}`}>
                      {u.is_active ? "Hoạt động" : "Đã khóa"}
                    </span>
                  </td>
                  <td className="px-4 py-3 hidden lg:table-cell text-xs text-gray-400">{formatDateTime(u.updated_at)}</td>
                  <td className="px-4 py-3 text-right" onClick={(e) => e.stopPropagation()}>
                    <div className="relative inline-block">
                      <button onClick={() => setActionMenu(actionMenu === u.id ? null : u.id)}
                        className="p-1.5 rounded-lg hover:bg-gray-100 transition-colors">
                        <MoreVertical className="w-4 h-4 text-gray-400" />
                      </button>
                      {actionMenu === u.id && (
                        <>
                          <div className="fixed inset-0 z-40" onClick={() => setActionMenu(null)} />
                          <div className="absolute right-0 mt-1 w-48 rounded-xl border bg-white z-50 py-1 animate-scale-in"
                            style={{ borderColor: "var(--border)", boxShadow: "var(--shadow-lg)" }}>
                            <p className="px-3 py-1.5 text-xs text-gray-400 font-semibold">Đổi vai trò</p>
                            {["user", "admin", "content_creator", "content_reviewer"]
                              .filter((r) => r !== u.role)
                              .map((r) => (
                                <button key={r} onClick={() => changeRole(u.id, r)}
                                  className="flex items-center gap-2 w-full px-3 py-2 text-sm text-gray-700 hover:bg-gray-50">
                                  <Shield className="w-3.5 h-3.5" /> {formatRoleName(r)}
                                </button>
                              ))}
                            <hr className="my-1" style={{ borderColor: "var(--border)" }} />
                            <button onClick={() => toggleActive(u.id, u.is_active)}
                              className={`flex items-center gap-2 w-full px-3 py-2 text-sm ${u.is_active ? "text-red-600 hover:bg-red-50" : "text-green-600 hover:bg-green-50"}`}>
                              <Ban className="w-3.5 h-3.5" /> {u.is_active ? "Vô hiệu hóa" : "Kích hoạt"}
                            </button>
                            <button onClick={() => resetPassword(u.id)}
                              className="flex items-center gap-2 w-full px-3 py-2 text-sm text-yellow-600 hover:bg-yellow-50">
                              <Key className="w-3.5 h-3.5" /> Cấp lại mật khẩu
                            </button>
                          </div>
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {/* Pagination */}
        <div className="flex items-center justify-between px-6 py-4 border-t border-gray-100 bg-gray-50/50">
          <p className="text-xs sm:text-sm font-semibold text-gray-600">
            Trang {page + 1} / {totalPages || 1} (Tổng {total} người dùng)
          </p>
          <div className="flex items-center gap-2">
            <button
              disabled={page === 0}
              onClick={() => setPage(page - 1)}
              className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <span className="text-xs font-bold px-3 py-1 bg-white border border-gray-200 rounded-xl text-indigo-600">
              {page + 1}
            </span>
            <button
              disabled={page >= totalPages - 1 || totalPages <= 1}
              onClick={() => setPage(page + 1)}
              className="p-2 rounded-xl border border-gray-200 bg-white hover:bg-gray-50 disabled:opacity-40 transition-all shadow-xs"
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>

      {/* Modal tạo tài khoản */}
      {showCreateModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowCreateModal(false)}>
          <div className="absolute inset-0 bg-black/40" />
          <div className="relative bg-white rounded-2xl p-6 w-full max-w-md animate-scale-in" style={{ boxShadow: "var(--shadow-xl)" }}
            onClick={(e) => e.stopPropagation()}>
            <h3 className="text-lg font-bold text-gray-900 mb-4">Tạo tài khoản mới</h3>
            <form onSubmit={handleCreateUser} className="space-y-3">
              <input name="email" type="email" required placeholder="Email"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <input name="username" type="text" required placeholder="Username"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <input name="fullName" type="text" placeholder="Họ tên"
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <input name="password" type="password" required placeholder="Mật khẩu" minLength={8}
                className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }} />
              <select name="role" className="w-full px-4 py-2.5 text-sm rounded-xl border bg-gray-50 focus:outline-none focus:ring-2 focus:ring-indigo-500" style={{ borderColor: "var(--border)" }}>
                <option value="user">Người dùng</option>
                <option value="admin">Admin</option>
                <option value="content_creator">Content Creator</option>
                <option value="content_reviewer">Content Reviewer</option>
              </select>
              <div className="flex gap-3 pt-2">
                <button type="button" onClick={() => setShowCreateModal(false)}
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl border hover:bg-gray-50 transition-all" style={{ borderColor: "var(--border)" }}>
                  Hủy
                </button>
                <button type="submit"
                  className="flex-1 px-4 py-2.5 text-sm font-semibold rounded-xl text-white transition-all"
                  style={{ background: "linear-gradient(135deg, #6366f1, #4f46e5)" }}>
                  Tạo
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
