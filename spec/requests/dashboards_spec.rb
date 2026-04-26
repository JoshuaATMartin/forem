require "rails_helper"

RSpec.describe "Dashboards", type: :request do
  let(:user) { create(:user) }

  before do
    sign_in user
  end

  describe "GET /dashboard - article archiving and pagination" do
    context "when user has archived and non-archived articles" do
      before do
        # Create 30 articles: 20 non-archived, 10 archived
        create_list(:article, 20, user: user, archived: false)
        create_list(:article, 10, user: user, archived: true)
      end

      it "shows only non-archived articles by default" do
        get "/dashboard"

        expect(response).to have_http_status(:success)
        # With ARTICLES_PER_PAGE = 25, we should see all 20 non-archived articles on page 1
        # (not 25 slots with some blanks)
        expect(assigns(:articles).count).to eq(20)
        expect(assigns(:articles).all?(&:archived?)).to be(false)
      end

      it "paginates correctly with only non-archived articles" do
        # Create 55 non-archived articles (more than ARTICLES_PER_PAGE of 25)
        create_list(:article, 25, user: user, archived: false)

        get "/dashboard"

        # Page 1 should have 25 articles, all non-archived
        expect(assigns(:articles).count).to eq(25)
        expect(assigns(:articles).all? { |a| !a.archived? }).to be(true)
      end

      it "shows archived articles when show_archived param is true" do
        get "/dashboard", params: { show_archived: "true" }

        expect(response).to have_http_status(:success)
        # Should include both archived and non-archived (30 total, fitting on one page)
        expect(assigns(:articles).count).to eq(30)
      end

      it "does not show archived articles when show_archived is false" do
        get "/dashboard", params: { show_archived: "false" }

        expect(response).to have_http_status(:success)
        # Should only show non-archived
        expect(assigns(:articles).count).to eq(20)
        expect(assigns(:articles).all? { |a| !a.archived? }).to be(true)
      end

      it "respects show_archived param across pages" do
        # Create 60 non-archived articles (more than 2 pages at 25 per page)
        create_list(:article, 30, user: user, archived: false)

        # Page 1 without show_archived
        get "/dashboard", params: { page: 1 }
        page1_count = assigns(:articles).count
        expect(page1_count).to eq(25)

        # Page 2 without show_archived
        get "/dashboard", params: { page: 2 }
        page2_count = assigns(:articles).count
        expect(page2_count).to eq(25)

        # Page 3 without show_archived
        get "/dashboard", params: { page: 3 }
        page3_count = assigns(:articles).count
        expect(page3_count).to eq(10) # 50 non-archived total, 10 on page 3

        # With show_archived, should have all 60 on page 1 (less than 100 items)
        get "/dashboard", params: { show_archived: "true", page: 1 }
        all_count = assigns(:articles).count
        expect(all_count).to eq(60)
      end
    end

    context "when user has no articles" do
      it "redirects to following_tags page" do
        get "/dashboard"

        # This is the existing behavior from the controller
        expect(response).to redirect_to(dashboard_following_tags_path)
      end
    end

    context "with :non_archived scope" do
      it "Article.non_archived returns only non-archived articles" do
        create(:article, user: user, archived: false)
        create(:article, user: user, archived: true)

        result = Article.non_archived

        expect(result.count).to eq(1)
        expect(result.all? { |a| !a.archived? }).to be(true)
      end
    end
  end

  describe "GET /dashboard with state filter and archiving" do
    context "when filtering by type (status vs full_post) and archiving" do
      before do
        # Create statuses (type_of: 1) and full posts (type_of: 0)
        create_list(:article, 5, user: user, type_of: 0, archived: false) # full_posts
        create_list(:article, 3, user: user, type_of: 1, archived: false) # statuses
        create_list(:article, 2, user: user, type_of: 0, archived: true)  # archived full_posts
        create_list(:article, 1, user: user, type_of: 1, archived: true)  # archived statuses
      end

      it "shows non-archived full_posts by default" do
        get "/dashboard"

        expect(assigns(:articles).count).to eq(5)
        expect(assigns(:articles).all? { |a| !a.archived? && a.full_post? }).to be(true)
      end

      it "shows non-archived statuses when state=status" do
        get "/dashboard", params: { state: "status" }

        expect(assigns(:articles).count).to eq(3)
        expect(assigns(:articles).all? { |a| !a.archived? && a.status? }).to be(true)
      end

      it "shows all statuses (archived and non-archived) when state=status and show_archived=true" do
        get "/dashboard", params: { state: "status", show_archived: "true" }

        expect(assigns(:articles).count).to eq(4) # 3 non-archived + 1 archived
        expect(assigns(:articles).all? { |a| a.status? }).to be(true)
      end
    end
  end
end
