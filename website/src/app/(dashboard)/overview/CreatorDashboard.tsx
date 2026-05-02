import { createClient } from "@/lib/supabase/server";
import { User } from "@supabase/supabase-js";
import Link from "next/link";
import { Headphones, Star, MessageSquare, PlayCircle, BarChart2 } from "lucide-react";
import { formatDateTime } from "@/lib/utils/format";

export default async function CreatorDashboard({ user }: { user: User }) {
  const supabase = await createClient();

  // 1. Lấy bài học mới nhất
  const { data: latestLesson } = await supabase
    .from("lessons")
    .select("id, title, created_at, listen_count, avg_rating, is_approved, is_hidden")
    .eq("creator_id", user.id)
    .order("created_at", { ascending: false })
    .limit(1)
    .single();

  // 2. Tính tổng lượt nghe, tổng rating
  const { data: allLessons } = await supabase
    .from("lessons")
    .select("listen_count, avg_rating, rating_count")
    .eq("creator_id", user.id);

  const totalListens = allLessons?.reduce((acc, l) => acc + (l.listen_count || 0), 0) || 0;
  const totalRatings = allLessons?.reduce((acc, l) => acc + (l.rating_count || 0), 0) || 0;

  // 3. Số người theo dõi (Followers)
  const { count: followersCount } = await supabase
    .from("follows")
    .select("*", { count: "exact", head: true })
    .eq("following_id", user.id);

  // 4. Bình luận gần đây
  const { data: recentComments } = await supabase
    .from("comments")
    .select("id, content, created_at, profiles!comments_user_id_fkey(full_name, avatar_url), lessons!inner(id, title)")
    .eq("lessons.creator_id", user.id)
    .order("created_at", { ascending: false })
    .limit(3);

  return (
    <div className="space-y-6">
      <div className="mb-6">
        <h1 className="text-2xl lg:text-3xl font-bold text-gray-900">Trang tổng quan của Kênh</h1>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        
        {/* Cột 1: Hiệu suất bài học mới nhất */}
        <div className="p-6 rounded-2xl border bg-white shadow-sm flex flex-col hover:shadow-md transition-shadow" style={{ borderColor: "var(--border)" }}>
          <h2 className="text-lg font-bold text-gray-900 mb-4 flex items-center gap-2">
            <PlayCircle className="w-5 h-5 text-indigo-600" />
            Hiệu suất bài học mới nhất
          </h2>
          {latestLesson ? (
            <div className="flex-1">
              <div className="aspect-video bg-gray-100 rounded-xl mb-4 flex items-center justify-center overflow-hidden relative">
                <div className="absolute inset-0 opacity-20" style={{ background: "linear-gradient(135deg, #6366f1, #a855f7)" }}></div>
                <Headphones className="w-12 h-12 text-indigo-400 relative z-10" />
              </div>
              <h3 className="font-bold text-gray-900 line-clamp-2 mb-1">{latestLesson.title}</h3>
              <p className="text-xs text-gray-500 mb-4">{formatDateTime(latestLesson.created_at)}</p>
              
              <div className="space-y-3">
                <div className="flex justify-between items-center py-2 border-b border-gray-100">
                  <span className="text-sm text-gray-600">Trạng thái</span>
                  <span className={`text-xs font-bold px-2 py-1 rounded-md ${latestLesson.is_approved ? 'bg-green-100 text-green-700' : 'bg-yellow-100 text-yellow-700'}`}>
                    {latestLesson.is_approved ? "Đã duyệt" : "Chờ duyệt"}
                  </span>
                </div>
                <div className="flex justify-between items-center py-2 border-b border-gray-100">
                  <span className="text-sm text-gray-600">Lượt nghe</span>
                  <span className="text-sm font-bold text-gray-900">{latestLesson.listen_count || 0}</span>
                </div>
                <div className="flex justify-between items-center py-2">
                  <span className="text-sm text-gray-600">Đánh giá</span>
                  <span className="text-sm font-bold text-gray-900 flex items-center gap-1">
                    {latestLesson.avg_rating || 0} <Star className="w-3 h-3 text-yellow-500 fill-yellow-500" />
                  </span>
                </div>
              </div>
            </div>
          ) : (
            <div className="flex-1 flex flex-col items-center justify-center text-center p-6">
              <p className="text-gray-500 text-sm mb-4">Bạn chưa đăng bài học nào.</p>
              <Link href="/creator/upload" className="text-indigo-600 font-bold text-sm hover:underline">
                Đăng bài ngay
              </Link>
            </div>
          )}
          <div className="mt-4 pt-2 border-t border-gray-100">
            <Link href="/creator/my-lessons" className="block text-center text-sm font-bold text-indigo-600 hover:text-indigo-800 transition-colors">
              XEM SỐ LIỆU PHÂN TÍCH BÀI HỌC
            </Link>
          </div>
        </div>

        {/* Cột 2: Phân tích kênh */}
        <div className="p-6 rounded-2xl border bg-white shadow-sm flex flex-col hover:shadow-md transition-shadow" style={{ borderColor: "var(--border)" }}>
          <h2 className="text-lg font-bold text-gray-900 mb-4 flex items-center gap-2">
            <BarChart2 className="w-5 h-5 text-indigo-600" />
            Số liệu phân tích kênh
          </h2>
          
          <div className="mb-6">
            <p className="text-sm text-gray-600 mb-1">Người theo dõi hiện tại</p>
            <p className="text-4xl font-extrabold text-gray-900">{followersCount || 0}</p>
          </div>

          <div className="border-t border-gray-100 pt-4 mb-6">
            <h3 className="text-sm font-bold text-gray-900 mb-3">Tóm tắt</h3>
            <div className="space-y-4">
              <div>
                <p className="text-sm text-gray-600 flex justify-between">
                  <span>Lượt nghe</span>
                  <span className="font-bold text-gray-900">{totalListens}</span>
                </p>
              </div>
              <div>
                <p className="text-sm text-gray-600 flex justify-between">
                  <span>Lượt đánh giá</span>
                  <span className="font-bold text-gray-900">{totalRatings}</span>
                </p>
              </div>
            </div>
          </div>
          
          <div className="border-t border-gray-100 pt-4 flex-1">
            <h3 className="text-sm font-bold text-gray-900 mb-3">Bài học hàng đầu</h3>
            <p className="text-xs text-gray-500 italic">Tính năng đang cập nhật...</p>
          </div>
          
          <div className="mt-4 pt-2 border-t border-gray-100">
            <Link href="/creator/my-lessons" className="block text-center text-sm font-bold text-indigo-600 hover:text-indigo-800 transition-colors">
              CHUYỂN ĐẾN SỐ LIỆU PHÂN TÍCH KÊNH
            </Link>
          </div>
        </div>

        {/* Cột 3: Bình luận & Hoạt động gần đây */}
        <div className="p-6 rounded-2xl border bg-white shadow-sm flex flex-col hover:shadow-md transition-shadow" style={{ borderColor: "var(--border)" }}>
          <h2 className="text-lg font-bold text-gray-900 mb-4 flex items-center gap-2">
            <MessageSquare className="w-5 h-5 text-indigo-600" />
            Bình luận gần đây
          </h2>
          
          {recentComments && recentComments.length > 0 ? (
            <div className="space-y-4 flex-1">
              {recentComments.map(comment => {
                const authorName = (comment.profiles as any)?.full_name || "Người dùng ẩn danh";
                const lessonTitle = (comment.lessons as any)?.title || "Bài học không xác định";
                return (
                  <div key={comment.id} className="flex gap-3 border-b border-gray-50 pb-3 last:border-0 last:pb-0">
                    <div className="w-8 h-8 rounded-full bg-indigo-100 flex items-center justify-center text-indigo-700 font-bold flex-shrink-0 text-xs">
                      {authorName.charAt(0)}
                    </div>
                    <div>
                      <p className="text-xs text-gray-500 mb-1">
                        <span className="font-bold text-gray-700">{authorName}</span> đã bình luận về <span className="text-gray-700 font-medium">"{lessonTitle}"</span>
                      </p>
                      <p className="text-sm text-gray-800 line-clamp-3 bg-gray-50 p-2.5 rounded-lg border border-gray-100">
                        "{comment.content}"
                      </p>
                    </div>
                  </div>
                );
              })}
            </div>
          ) : (
            <div className="flex-1 flex items-center justify-center">
              <p className="text-gray-500 text-sm">Chưa có bình luận nào.</p>
            </div>
          )}
          
          <div className="mt-4 pt-2 border-t border-gray-100">
            <Link href="/creator/comments" className="block text-center text-sm font-bold text-indigo-600 hover:text-indigo-800 transition-colors">
              XEM THÊM
            </Link>
          </div>
        </div>

      </div>
    </div>
  );
}
