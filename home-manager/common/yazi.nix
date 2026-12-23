{
  pkgs,
  ...
}:
{
  programs.yazi = {
    enable = true;
    package = pkgs.yazi;
    enableBashIntegration = true;
    plugins = {
      inherit (pkgs.yaziPlugins) git smart-enter toggle-pane;
      mddog = ./mddog.yazi;
    };
    settings = {
      mgr = {
        ratio = [
          1
          3
          4
        ];
      };
      # Yazi's 600x900 default would shrink the mddog page preview
      preview = {
        max_width = 4000;
        max_height = 4000;
      };
      opener = {
        extract = [
          {
            run = "ya pub extract --list %s";
            desc = "Extract here";
            for = "unix";
          }
        ];
        mddog = [
          {
            run = "mdd %s1";
            block = true;
            desc = "mddog";
            for = "unix";
          }
        ];
        pager = [
          {
            run = "\${PAGER:-less} %s";
            block = true;
            desc = "Pager";
            for = "unix";
          }
        ];
      };
      # Mail files would go to xdg-open; read them in the pager in place instead
      open.prepend_rules = [
        {
          mime = "message/*";
          use = [
            "pager"
            "edit"
            "reveal"
          ];
        }
        {
          url = "*.md";
          use = [
            "mddog"
            "edit"
            "reveal"
          ];
        }
      ];
      plugin.prepend_previewers = [
        {
          url = "*.md";
          run = "mddog";
        }
        {
          url = "*.markdown";
          run = "mddog";
        }
      ];
      plugin.prepend_fetchers = [
        {
          id = "git";
          url = "*";
          run = "git";
          group = "2";
        }
        {
          id = "git";
          url = "*/";
          run = "git";
          group = "2";
        }
      ];
    };
    keymap = {
      mgr.prepend_keymap = [
        {
          run = "close";
          on = "q";
          desc = "Close tab or quit on last tab";
        }
        {
          run = "shell 'ripdrag -bx %s 2>/dev/null &' --confirm";
          on = "<C-d>";
          desc = "Activate ripdrag for current selection";
        }
        {
          run = "plugin smart-enter";
          on = "l";
          desc = "Enter child directory or open file";
        }
        {
          run = "plugin smart-enter";
          on = "<Enter>";
          desc = "Enter child directory or open file";
        }
        {
          run = "shell $SHELL --block";
          on = "!";
          desc = "Open shell here";
        }
        {
          run = "plugin toggle-pane max-preview";
          on = "i";
          desc = "Maximize or restore the preview pane";
        }
        {
          run = "shell 'wl-copy < %s1'";
          on = "C";
          desc = "Copy file contents to clipboard";
        }
      ];
    };
    initLua = ''
      require("git"):setup()
      Status:children_add(function()
        local h = cx.active.current.hovered
        if not h or ya.target_family() ~= "unix" then
          return ""
        end

        return ui.Line {
          ui.Span(ya.user_name(h.cha.uid) or tostring(h.cha.uid)):fg("magenta"),
          ":",
          ui.Span(ya.group_name(h.cha.gid) or tostring(h.cha.gid)):fg("magenta"),
          " ",
        }
      end, 500, Status.RIGHT)
      Header:children_add(function()
        if ya.target_family() ~= "unix" then
          return ""
        end
        return ui.Span(ya.user_name() .. "@" .. ya.host_name() .. ":"):fg("blue")
      end, 500, Header.LEFT)
    '';
  };
}
