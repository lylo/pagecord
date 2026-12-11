module Admin::UsersHelper
  def user_detail(label, value = nil, &block)
    tag.div class: "sheet-bleed grid grid-cols-[8rem_minmax(0,1fr)] gap-x-4 py-3 text-sm" do
      tag.div(label, class: "font-medium text-strong") + tag.div(block ? capture(&block) : value, class: "text-muted [overflow-wrap:anywhere]")
    end
  end
end
