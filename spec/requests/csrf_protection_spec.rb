require 'rails_helper'

RSpec.describe "CSRF protection", type: :request do
  let(:user_attributes) do
    {
      first_name: "System",
      last_name: "Administrator",
      email: "admin@petitions.parliament.scot",
      password: "L3tme1n!",
      password_confirmation: "L3tme1n!"
    }
  end

  let(:login_params) do
    { email: "admin@petitions.parliament.scot", password: "L3tme1n!" }
  end

  def authenticity_token
    response.body[/name="authenticity_token" value="([^"]+)"/, 1]
  end

  def login
    get "/admin/login"
    post "/admin/user_sessions", params: { admin_user_session: login_params, authenticity_token: authenticity_token }
    expect(response).to redirect_to("https://moderate.petitions.parliament.scot/admin")
  end

  before do
    FactoryBot.create(:sysadmin_user, user_attributes)

    host! "moderate.petitions.parliament.scot"
    https!
  end

  context "when a logged in user submits a form without a valid token" do
    before { login }

    it "logs out the user rather than only resetting the session" do
      post "/admin/tags", params: { tag: { name: "Forged" }, authenticity_token: "invalid" }

      expect(response).to redirect_to("https://moderate.petitions.parliament.scot/admin/login")
      expect(flash[:alert]).to eq("Your session couldn't be verified, please log in again")
      expect(Tag.where(name: "Forged")).not_to exist

      get "/admin"
      expect(response).to redirect_to("https://moderate.petitions.parliament.scot/admin/login")
    end

    it "invalidates the admin_user_credentials cookie" do
      credentials = cookies["admin_user_credentials"]
      post "/admin/tags", params: { tag: { name: "Forged" } }

      reset!
      host! "moderate.petitions.parliament.scot"
      https!
      cookies["admin_user_credentials"] = credentials

      get "/admin"
      expect(response).to redirect_to("https://moderate.petitions.parliament.scot/admin/login")
    end

    it "doesn't log out the user when the token is valid" do
      get "/admin/tags/new"
      post "/admin/tags", params: { tag: { name: "Valid" }, authenticity_token: authenticity_token }

      expect(response).to redirect_to("https://moderate.petitions.parliament.scot/admin/tags")
      expect(Tag.where(name: "Valid")).to exist
    end

    it "raises an error for the delayed job interface" do
      expect {
        put "/admin/delayed/jobs/1/queue"
      }.to raise_error(ActionController::InvalidAuthenticityToken)
    end
  end

  it "makes the admin_user_credentials cookie SameSite=Lax" do
    login

    cookie = Array(response.headers["Set-Cookie"]).flat_map { |c| c.split("\n") }.find { |c| c.start_with?("admin_user_credentials=") }
    expect(cookie).to match(/; samesite=lax/i)
  end
end
