module Rabbix::UsersHelper
  def user_sort_header(column)
    label = { "employee_count" => "スタッフ数", "staff_restrict" => "上限",
              "schedule_count" => "出張数", "trip_expense_count" => "交通費件数" }.fetch(column) do
      User.human_attribute_name(column)
    end
    active = @sort_column == column
    sort = (@sort_direction == "asc" ? "ascending" : "descending") if active
    arrows = [["asc", "▲", "昇順"], ["desc", "▼", "降順"]].map do |direction, arrow, description|
      selected = active && @sort_direction == direction
      order = direction == "asc" ? column : "#{column} DESC"
      title = "#{label}を#{description}で並べ替え"
      link_to arrow, rabbix_users_path(name: params[:name].presence, order: order),
              class: "btn btn-sm px-1 #{selected ? 'btn-primary' : 'btn-outline-secondary border-0'}",
              title: title, aria: { label: title }
    end
    tag.th(scope: "col", class: "text-nowrap", aria: { sort: sort }) do
      safe_join([label, tag.div(safe_join(arrows), class: "d-flex")])
    end
  end
end
