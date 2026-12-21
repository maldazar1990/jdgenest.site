var __defProp = Object.defineProperty;
var __defNormalProp = (obj, key, value) => key in obj ? __defProp(obj, key, { enumerable: true, configurable: true, writable: true, value }) : obj[key] = value;
var __publicField = (obj, key, value) => __defNormalProp(obj, typeof key !== "symbol" ? key + "" : key, value);
import "bootstrap-5/dist/js/bootstrap.bundle.js";
import "@fortawesome/fontawesome-free/js/all.min.js";
import { LitElement, html } from "lit";
import axios from "axios";
class CommentText extends LitElement {
  static get properties() {
    return {
      content: { type: Object }
    };
  }
  constructor(props) {
    super(props);
  }
  render() {
    console.log(this.content.value);
    return html`
        
            <p slot="comment">${this.content.value}</p>
        
    `;
  }
}
customElements.define("comment-text", CommentText);
class Commentaire extends LitElement {
  constructor() {
    super();
    this.commentlist = [];
  }
  render() {
    return html`
        <slot name="comment">

          
        </slot>
        ${this.commentlist.map(
      (post) => html`<comment-text .content=${post}>`
    )}
        <h2>Commentaire</h2>
        <p>Vous pouvez laisser un commentaire</p>
        <form @submit=${this.commentPost} class="">
          <div class="form-group">
              <label for="commentaire">Commentaire</label>
              <textarea required class="form-control" id="commentaire" name="commentaire" rows="3" ></textarea>
          </div>
          <button type="submit"  class="btn btn-primary">Envoyer</button>
        </form>
    `;
  }
  commentPost(event) {
    event.preventDefault();
    let value = this.comment.value;
    let submit = this.submit;
    if (value !== "") {
      this.commentlist = [
        ...this.commentlist,
        { value }
      ];
      this.comment.value = "";
      submit.disabled = true;
      axios.post(APIURI + "comment", {
        patate: value,
        id: this.id
      }, {
        headers: {
          "Content-Type": "application/json"
        }
      }).then(function(response) {
      }).catch(
        function(error) {
          console.log(error);
        }
      );
      axios.get(APIURI + "comment/" + this.id).then((function(response) {
        this.commentlist = [
          ...this.commentlist,
          response.comments.map(
            (comment) => this.commentLis.exists()
          )
        ];
      }).bind(this)).catch(
        function(error) {
          console.log(error);
        }
      );
      setTimeout(function() {
        submit.disabled = false;
      }, 2e3);
    }
  }
  get comment() {
    var _a;
    return ((_a = this.renderRoot) == null ? void 0 : _a.querySelector("#commentaire")) ?? null;
  }
  get submit() {
    var _a;
    return ((_a = this.renderRoot) == null ? void 0 : _a.querySelector("button[type='submit']")) ?? null;
  }
}
__publicField(Commentaire, "properties", {
  commentlist: { type: Object },
  id: { type: Number }
});
customElements.define("comment-element", Commentaire);
function cleanByTag(e) {
  let classOrder = this.dataset.class;
  e.target.classList.remove("bg-primary");
  e.target.classList.add("bg-secondary");
  document.querySelectorAll(".clean-tag").forEach(function(e2) {
    e2.classList.remove("d-none");
  });
  document.querySelectorAll("a[data-listclass]:not([data-listclass*='" + classOrder + "'])").forEach(function(e2) {
    e2.classList.add("bg-primary");
    e2.classList.remove("bg-secondary");
  });
  document.querySelectorAll("li[data-listclass*='" + classOrder + "']").forEach(function(e2) {
    e2.classList.remove("d-none");
  });
  document.querySelectorAll("li[data-listclass]:not([data-listclass*='" + classOrder + "'])").forEach(function(e2) {
    e2.classList.add("d-none");
  });
  document.querySelectorAll("div[data-listclass*='" + classOrder + "']").forEach(function(e2) {
    e2.classList.remove("d-none");
  });
  document.querySelectorAll("div[data-listclass]:not([data-listclass*='" + classOrder + "'])").forEach(function(e2) {
    e2.classList.add("d-none");
  });
}
function resetTags(event) {
  event.target.classList.add("d-none");
  document.querySelectorAll("li[data-listclass]").forEach(function(e) {
    e.classList.remove("d-none");
  });
  document.querySelectorAll("div[data-listclass]").forEach(function(e) {
    e.classList.remove("d-none");
  });
  document.querySelectorAll(".order").forEach(function(e) {
    e.classList.remove("bg-secondary");
    e.classList.add("bg-primary");
  });
}
document.addEventListener("DOMContentLoaded", (event) => {
  if (document.querySelector("#title")) ;
  document.querySelectorAll(".order").forEach(
    function(e) {
      e.addEventListener("click", cleanByTag, false);
      e.addEventListener("touchstart", cleanByTag, false);
    }
  );
  document.querySelectorAll(".clean-tag").forEach(function(e) {
    e.addEventListener("click", resetTags, false);
    e.addEventListener("touchstart", resetTags, false);
  });
  document.querySelectorAll("pre > code").forEach((el) => {
    let button = document.createElement("button");
    button.className = "copy-button";
    button.innerHTML = "Cliquez pour copier";
    el.parentNode.insertBefore(button, el);
    button.addEventListener("click touchstart", (e) => {
      let text = el.innerText;
      navigator.clipboard.writeText(text);
      button.innerHTML = "Copié !";
    });
  });
  let head = document.querySelector(".header");
  let title = document.querySelector("#titlewebsite");
  let collnav = document.getElementById("navigation");
  if (head != null && title != null && collnav != null) {
    collnav.addEventListener("hidden.bs.collapse", function() {
      head.classList.add("justify-content-center");
      title.style.top = "";
    });
    collnav.addEventListener("show.bs.collapse", function() {
      head.classList.remove("justify-content-center");
      title.style.top = "10px";
    });
  }
  let savon = document.querySelector("#savon");
  if (savon != null) {
    savon.addEventListener("click", function(e) {
      let falseField = document.querySelectorAll(".fieldFormClass");
      falseField.forEach(function(e2) {
        e2.removeAttribute("required");
      });
    });
    savon.addEventListener("focus", function(e) {
      let falseField = document.querySelectorAll(".fieldFormClass");
      falseField.forEach(function(e2) {
        e2.removeAttribute("required");
      });
    });
  }
});
