export default function LoginPage() {
  // TODO: Implement login form
  // - Email + password login via Supabase Auth
  // - Role-based redirect after login
  // - Only admin, content_creator, content_reviewer can access website
  return (
    <div>
      <h1 className="text-2xl font-bold text-center mb-6">Đăng nhập quản trị</h1>
      <form>
        <div className="mb-4">
          <label className="block text-sm font-medium mb-1">Email</label>
          <input type="email" className="w-full p-3 border rounded-lg" placeholder="email@example.com" />
        </div>
        <div className="mb-6">
          <label className="block text-sm font-medium mb-1">Mật khẩu</label>
          <input type="password" className="w-full p-3 border rounded-lg" placeholder="••••••••" />
        </div>
        <button type="submit" className="w-full p-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition">
          Đăng nhập
        </button>
      </form>
    </div>
  );
}
